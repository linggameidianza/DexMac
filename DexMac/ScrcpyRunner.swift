import AppKit
import Foundation
import Observation

/// A device reported by `adb devices`.
struct ADBDevice: Identifiable, Hashable {
    let serial: String
    let state: String
    var id: String { serial }

    /// Network devices show up as "ip:port", or as an mDNS name when paired via Wireless debugging.
    var isWireless: Bool {
        serial.contains(":") || serial.contains("._adb-tls-connect.")
    }

    var isReady: Bool { state == "device" }
}

/// Wraps the `adb` and `scrcpy` command line tools so the GUI can drive them.
@Observable
final class ScrcpyRunner {
    private(set) var devices: [ADBDevice] = []
    private(set) var log: String = ""
    private(set) var isRunning = false
    /// USB devices that have Wi-Fi debugging (adb over TCP) switched on and are ready to connect wirelessly.
    private(set) var wifiEnabledSerials: Set<String> = []

    private var scrcpyProcess: Process?

    /// Common install locations for Homebrew (Apple silicon and Intel) and MacPorts.
    /// GUI apps don't inherit the shell PATH, so we have to search these explicitly.
    static let searchPaths = ["/opt/homebrew/bin", "/usr/local/bin", "/opt/local/bin", "/usr/bin"]

    var scrcpyPath: String? { Self.locate("scrcpy") }
    var adbPath: String? { Self.locate("adb") }

    static func locate(_ tool: String) -> String? {
        searchPaths
            .map { "\($0)/\(tool)" }
            .first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    /// Environment with the Homebrew paths prepended so scrcpy can find adb.
    private var environment: [String: String] {
        var env = ProcessInfo.processInfo.environment
        let existing = env["PATH"] ?? ""
        env["PATH"] = (Self.searchPaths + [existing]).joined(separator: ":")
        if let adbPath { env["ADB"] = adbPath }
        return env
    }

    // MARK: - Logging

    func appendLog(_ text: String) {
        log += text.hasSuffix("\n") ? text : text + "\n"
    }

    func clearLog() {
        log = ""
    }

    // MARK: - adb

    /// Runs an adb command to completion and returns its combined output.
    @discardableResult
    /// - Parameter quiet: Skip logging, used for background status polling so the console stays readable.
    func runADB(_ arguments: [String], quiet: Bool = false) async -> String {
        guard let adbPath else {
            if !quiet { appendLog("adb not found. Install with: brew install --cask android-platform-tools") }
            return ""
        }
        if !quiet { appendLog("$ adb \(arguments.joined(separator: " "))") }
        let env = environment
        let output = await Task.detached {
            Self.runToCompletion(executable: adbPath, arguments: arguments, environment: env)
        }.value
        if !quiet && !output.isEmpty { appendLog(output) }
        return output
    }

    nonisolated private static func runToCompletion(executable: String, arguments: [String], environment: [String: String]) -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.environment = environment
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        do {
            try process.run()
        } catch {
            return "Failed to run \(executable): \(error.localizedDescription)"
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func refreshDevices(quiet: Bool = false) async {
        let output = await runADB(["devices"], quiet: quiet)
        // Skip the "List of devices attached" header; each remaining line is "<serial>\t<state>".
        let found: [ADBDevice] = output
            .split(separator: "\n")
            .filter { !$0.hasPrefix("List of devices") && !$0.hasPrefix("*") }
            .compactMap { line in
                let parts = line.split(whereSeparator: { $0 == "\t" || $0 == " " })
                guard parts.count >= 2 else { return nil }
                return ADBDevice(serial: String(parts[0]), state: String(parts[1]))
            }

        // For USB phones, check whether adb over TCP is listening (set by `adb tcpip 5555`).
        var wifiEnabled: Set<String> = []
        for device in found where device.isReady && !device.isWireless {
            let port = await runADB(["-s", device.serial, "shell", "getprop", "service.adb.tcp.port"], quiet: true)
            if let value = Int(port), value > 0 {
                wifiEnabled.insert(device.serial)
            }
        }

        // Only assign when changed, so the UI doesn't redraw on every poll.
        if found != devices { devices = found }
        if wifiEnabled != wifiEnabledSerials { wifiEnabledSerials = wifiEnabled }
    }

    /// Switches a USB-connected device to TCP/IP mode and returns its Wi-Fi IP if found.
    func enableWireless(serial: String?) async -> String? {
        var prefix: [String] = []
        if let serial, !serial.isEmpty { prefix = ["-s", serial] }
        await runADB(prefix + ["tcpip", "5555"])
        // adbd restarts after switching to TCP mode; give it a moment before querying again.
        try? await Task.sleep(for: .seconds(2))
        let output = await runADB(prefix + ["shell", "ip", "-f", "inet", "addr", "show", "wlan0"])
        await refreshDevices(quiet: true)
        // Parse "inet 192.168.1.23/24 ..." from the output.
        guard let range = output.range(of: #"inet (\d+\.\d+\.\d+\.\d+)"#, options: .regularExpression) else {
            return nil
        }
        return output[range].replacingOccurrences(of: "inet ", with: "")
    }

    func connect(address: String) async {
        let target = address.contains(":") ? address : "\(address):5555"
        await runADB(["connect", target])
        await refreshDevices()
    }

    func restartADBServer() async {
        await runADB(["kill-server"])
        await runADB(["start-server"])
        await refreshDevices()
    }

    // MARK: - scrcpy

    func start(arguments: [String]) {
        guard !isRunning else { return }
        guard let scrcpyPath else {
            appendLog("scrcpy not found. Install with: brew install scrcpy")
            return
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: scrcpyPath)
        process.arguments = arguments
        process.environment = environment

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        process.terminationHandler = { [weak self] proc in
            Task { @MainActor in
                self?.appendLog("scrcpy exited with status \(proc.terminationStatus)")
                self?.isRunning = false
                self?.scrcpyProcess = nil
            }
        }

        appendLog("$ scrcpy \(arguments.joined(separator: " "))")
        do {
            try process.run()
        } catch {
            appendLog("Failed to launch scrcpy: \(error.localizedDescription)")
            return
        }

        scrcpyProcess = process
        isRunning = true

        // Stream scrcpy output into the log as it arrives.
        Task { [weak self] in
            do {
                for try await line in pipe.fileHandleForReading.bytes.lines {
                    self?.appendLog(line)
                }
            } catch {
                self?.appendLog("Log stream ended: \(error.localizedDescription)")
            }
        }

        // Watch for the scrcpy window to appear, then bring it in front of DexMac.
        let pid = process.processIdentifier
        Task { [weak self] in
            // Connecting and starting the virtual display can take a while over Wi-Fi.
            for _ in 0..<120 {
                try? await Task.sleep(for: .milliseconds(250))
                guard let self, self.isRunning else { return }
                if Self.hasOnscreenWindow(pid: pid) {
                    self.bringToFront(pid: pid)
                    return
                }
            }
        }
    }

    /// Whether the given process currently has a visible window.
    /// Reading the owner PID and layer doesn't require Screen Recording permission.
    nonisolated private static func hasOnscreenWindow(pid: pid_t) -> Bool {
        guard let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]] else { return false }
        return windows.contains { info in
            (info[kCGWindowOwnerPID as String] as? pid_t) == pid
                && (info[kCGWindowLayer as String] as? Int) == 0
        }
    }

    /// Activates scrcpy so the DeX window appears in front of DexMac.
    /// DexMac is the active app when Launch is clicked, so the new window otherwise opens behind it.
    private func bringToFront(pid: pid_t) {
        guard let app = NSRunningApplication(processIdentifier: pid) else { return }
        // macOS uses cooperative activation: the active app must hand focus over explicitly.
        NSApp.yieldActivation(to: app)
        app.activate()
    }

    func stop() {
        scrcpyProcess?.terminate()
    }
}
