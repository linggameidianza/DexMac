import SwiftUI
import AppKit

/// Resolution presets for the DeX virtual display.
struct ResolutionPreset: Identifiable, Hashable {
    let name: String
    let width: Int
    let height: Int
    var id: String { "\(width)x\(height)" }

    static let all: [ResolutionPreset] = [
        .init(name: "HD", width: 1280, height: 720),
        .init(name: "HD+", width: 1600, height: 900),
        .init(name: "Full HD", width: 1920, height: 1080),
        .init(name: "WUXGA", width: 1920, height: 1200),
        .init(name: "QHD", width: 2560, height: 1440),
        .init(name: "WQXGA", width: 2560, height: 1600),
        .init(name: "MacBook Air 13\"", width: 2560, height: 1664),
        .init(name: "MacBook Pro 14\"", width: 3024, height: 1964),
        .init(name: "Ultrawide", width: 3440, height: 1440),
        .init(name: "4K UHD", width: 3840, height: 2160),
    ]
}

struct ContentView: View {
    @State private var runner = ScrcpyRunner()
    @State private var showConsole = false
    @State private var setupTopic: SetupGuideView.Topic?
    @AppStorage("hasSeenSetupGuide") private var hasSeenSetupGuide = false
    @AppStorage(AutoBlockerMode.storageKey) private var autoBlockerMode: AutoBlockerMode = .temporary
    @State private var showAutoBlockerReminder = false

    // Display
    @AppStorage("width") private var width = 1920
    @AppStorage("height") private var height = 1080
    @AppStorage("dpi") private var dpi = 160

    // Device
    @AppStorage("serial") private var serial = ""
    @AppStorage("wifiAddress") private var wifiAddress = ""

    // Video
    @AppStorage("codec") private var codec = "h264"
    @AppStorage("bitRate") private var bitRate = 8
    @AppStorage("maxFps") private var maxFps = 60
    @AppStorage("videoBuffer") private var videoBuffer = 0
    @AppStorage("noAudio") private var noAudio = false

    // Behavior
    @AppStorage("stayAwake") private var stayAwake = true
    @AppStorage("turnScreenOff") private var turnScreenOff = false
    @AppStorage("fullscreen") private var fullscreen = false
    @AppStorage("extraArgs") private var extraArgs = ""

    /// Builds the scrcpy argument list from the current settings.
    private var arguments: [String] {
        var args = ["--new-display=\(width)x\(height)/\(dpi)"]
        if !serial.isEmpty { args.append("--serial=\(serial)") }
        args.append("--video-codec=\(codec)")
        args.append("--video-bit-rate=\(bitRate)M")
        if maxFps > 0 { args.append("--max-fps=\(maxFps)") }
        if videoBuffer > 0 { args.append("--video-buffer=\(videoBuffer)") }
        if noAudio { args.append("--no-audio") }
        if stayAwake { args.append("--stay-awake") }
        if turnScreenOff { args.append("--turn-screen-off") }
        if fullscreen { args.append("--fullscreen") }
        args.append("--window-title=DexMac")
        args += extraArgs.split(separator: " ").map(String.init)
        return args
    }

    private var command: String {
        "scrcpy " + arguments.joined(separator: " ")
    }

    private var toolsMissing: Bool {
        runner.scrcpyPath == nil || runner.adbPath == nil
    }

    private var canLaunch: Bool {
        runner.scrcpyPath != nil && width > 0 && height > 0 && dpi > 0
    }

    private var status: String {
        if runner.isRunning { return "DeX is running" }
        switch runner.devices.count {
        case 0: return "No phone connected"
        case 1: return "1 phone connected"
        default: return "\(runner.devices.count) phones connected"
        }
    }

    // MARK: - Connection status

    private var usbDevices: [ADBDevice] { runner.devices.filter { !$0.isWireless } }
    private var wifiDevices: [ADBDevice] { runner.devices.filter(\.isWireless) }

    private var usbStatus: ConnectionStatus {
        if let device = usbDevices.first(where: \.isReady) {
            return .active("Connected · \(device.serial)")
        }
        if let device = usbDevices.first {
            switch device.state {
            case "unauthorized": return .attention("Tap Allow on your phone's USB debugging prompt")
            default: return .attention("Phone is \(device.state). Try unplugging and reconnecting")
            }
        }
        return .inactive("Not detected. Check USB debugging, Auto Blocker and the cable")
    }

    private var wifiStatus: ConnectionStatus {
        if let device = wifiDevices.first(where: \.isReady) {
            return .active("Connected · \(device.serial)")
        }
        if let device = wifiDevices.first {
            return .attention("\(device.serial) is \(device.state). Click Connect to retry")
        }
        if !runner.wifiEnabledSerials.isEmpty {
            return .attention("Enabled. Click Connect, then you can unplug the cable")
        }
        return .inactive("Off. Connect over USB and click Enable Wi-Fi Debugging")
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                displayPanel
                    .frame(width: 340)
                Divider()
                settingsForm
            }
            Divider()
            creditBar
        }
        .frame(minWidth: 860, minHeight: 600)
        .navigationSubtitle(status)
        .toolbar { toolbarContent }
        .inspector(isPresented: $showConsole) {
            console
                .inspectorColumnWidth(min: 260, ideal: 340, max: 520)
        }
        .sheet(item: $setupTopic) { topic in
            SetupGuideView(topic: topic)
        }
        .onChange(of: runner.isRunning) { wasRunning, isRunning in
            // A DeX session just ended: remind the user to restore Auto Blocker if they chose "temporary".
            if wasRunning && !isRunning && autoBlockerMode == .temporary {
                showAutoBlockerReminder = true
            }
        }
        .alert("Turn Auto Blocker Back On", isPresented: $showAutoBlockerReminder) {
            Button("OK") {}
            Button("Keep It Off Permanently", role: .destructive) {
                autoBlockerMode = .permanent
            }
        } message: {
            Text("DeX has stopped. To protect your phone again, open Settings › Security and privacy › Auto Blocker on your phone and switch it on.")
        }
        .task {
            await runner.refreshDevices()
            // Show the phone setup guide the first time DexMac is opened.
            if !hasSeenSetupGuide {
                hasSeenSetupGuide = true
                setupTopic = .usb
            }
            // Keep the status rows live as phones are plugged in, unplugged, or authorized.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3))
                await runner.refreshDevices(quiet: true)
            }
        }
    }

    private var creditBar: some View {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        return Text(verbatim: "DexMac \(version) · Made by ichio")
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
    }

    // MARK: - Display panel

    private var displayPanel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    DisplayPreview(width: width, height: height, dpi: dpi)
                        .frame(maxWidth: .infinity, maxHeight: 190)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: "\(width) × \(height)")
                            .font(.title2.weight(.semibold))
                            .monospacedDigit()
                        Text(workspaceDescription)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }

                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    Text("Resolution")
                        .font(.headline)

                    Picker("Preset", selection: presetBinding) {
                        Text("Custom").tag(ResolutionPreset?.none)
                        Divider()
                        ForEach(ResolutionPreset.all) { preset in
                            Text(verbatim: "\(preset.name)  \(preset.width) × \(preset.height)")
                                .tag(Optional(preset))
                        }
                    }
                    .labelsHidden()

                    HStack(spacing: 6) {
                        TextField("Width", value: $width, format: .number.grouping(.never))
                        Text(verbatim: "×")
                            .foregroundStyle(.secondary)
                        TextField("Height", value: $height, format: .number.grouping(.never))
                        Button {
                            swap(&width, &height)
                        } label: {
                            Image(systemName: "rectangle.portrait.rotate")
                        }
                        .help("Rotate between landscape and portrait")
                    }
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.center)
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Density")
                            .font(.headline)
                        Spacer()
                        TextField("DPI", value: $dpi, format: .number.grouping(.never))
                            .textFieldStyle(.roundedBorder)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 56)
                        Text("dpi")
                            .foregroundStyle(.secondary)
                    }

                    Slider(value: dpiSliderBinding, in: 80...400) {
                        Text("Density")
                    } minimumValueLabel: {
                        Text(verbatim: "A").font(.caption)
                    } maximumValueLabel: {
                        Text(verbatim: "A").font(.title3)
                    }
                    .labelsHidden()

                    Text("Lower density fits more on screen. Higher density makes text and icons larger.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(20)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    /// Describes the usable desktop size in dp, which is what actually determines how much fits.
    private var workspaceDescription: String {
        let factor = 160 / Double(max(dpi, 1))
        let dpWidth = Int((Double(width) * factor).rounded())
        let dpHeight = Int((Double(height) * factor).rounded())
        return "\(dpi) dpi · workspace \(dpWidth) × \(dpHeight)"
    }

    // MARK: - Settings

    private var settingsForm: some View {
        Form {
            if toolsMissing {
                Section {
                    if runner.scrcpyPath == nil {
                        installRow(tool: "scrcpy", command: "brew install scrcpy")
                    }
                    if runner.adbPath == nil {
                        installRow(tool: "adb", command: "brew install --cask android-platform-tools")
                    }
                } header: {
                    Text("Setup Required")
                } footer: {
                    Text("Run these in Terminal, then relaunch DexMac.")
                }
            }

            Section {
                StatusRow(title: "USB Debugging", status: usbStatus) {
                    setupTopic = .usb
                }
                StatusRow(title: "Wi-Fi Debugging", status: wifiStatus) {
                    setupTopic = .wifi
                }
            } header: {
                Text("Phone Status")
            }

            Section {
                Picker("Turn off Auto Blocker", selection: $autoBlockerMode) {
                    ForEach(AutoBlockerMode.allCases) { Text($0.title).tag($0) }
                }
                if autoBlockerMode == .permanent {
                    AutoBlockerCaution()
                }
            } header: {
                Text("Auto Blocker")
            } footer: {
                HStack(spacing: 4) {
                    Text(autoBlockerMode == .temporary
                         ? "Samsung's Auto Blocker blocks USB connections. DexMac will remind you to turn it back on when you stop DeX."
                         : "Samsung's Auto Blocker blocks USB connections. DexMac won't remind you to turn it back on.")
                    Button("How to check") { setupTopic = .autoBlocker }
                        .buttonStyle(.link)
                }
            }

            Section {
                TextField("Wi-Fi address", text: $wifiAddress, prompt: Text(verbatim: "192.168.1.20:5555"))
                HStack {
                    Button("Enable Wi-Fi Debugging") {
                        Task {
                            if let ip = await runner.enableWireless(serial: serial.isEmpty ? nil : serial) {
                                wifiAddress = "\(ip):5555"
                            }
                        }
                    }
                    Button("Connect") {
                        Task { await runner.connect(address: wifiAddress) }
                    }
                    .disabled(wifiAddress.isEmpty)
                    Spacer()
                    Button("Restart adb") {
                        Task { await runner.restartADBServer() }
                    }
                }
            } header: {
                Text("Wireless")
            } footer: {
                HStack(spacing: 4) {
                    Text("Connect over USB once, enable Wi-Fi debugging, then unplug and connect.")
                    Button("Learn more") { setupTopic = .wifi }
                        .buttonStyle(.link)
                }
            }

            Section("Video") {
                Picker("Codec", selection: $codec) {
                    Text(verbatim: "H.264").tag("h264")
                    Text(verbatim: "H.265").tag("h265")
                    Text(verbatim: "AV1").tag("av1")
                }
                .pickerStyle(.segmented)

                optionPicker("Bit rate", selection: $bitRate, options: [4, 8, 12, 16, 24, 32]) { "\($0) Mbps" }
                optionPicker("Frame rate", selection: $maxFps, options: [0, 30, 60, 90, 120]) { $0 == 0 ? "Unlimited" : "\($0) fps" }
                optionPicker("Buffer", selection: $videoBuffer, options: [0, 25, 50, 100, 200]) { $0 == 0 ? "None" : "\($0) ms" }

                HStack {
                    Spacer()
                    Button("Use Wi-Fi Settings") {
                        codec = "h265"
                        bitRate = 8
                        maxFps = 60
                        videoBuffer = 50
                        noAudio = true
                    }
                    .help("H.265, 8 Mbps, 60 fps, 50 ms buffer, no audio")
                }
            }

            Section("Behavior") {
                Toggle("Forward audio to Mac", isOn: forwardAudioBinding)
                Toggle("Keep phone awake", isOn: $stayAwake)
                Toggle("Turn phone screen off", isOn: $turnScreenOff)
                Toggle("Open in full screen", isOn: $fullscreen)
            }

            Section("Advanced") {
                TextField("Extra arguments", text: $extraArgs, prompt: Text(verbatim: "--show-touches"))
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Command")
                        Spacer()
                        Button("Copy") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(command, forType: .string)
                        }
                        .controlSize(.small)
                    }
                    Text(command)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .formStyle(.grouped)
    }

    private func installRow(tool: String, command: String) -> some View {
        LabeledContent(tool) {
            Text(command)
                .font(.system(.body, design: .monospaced))
                .textSelection(.enabled)
        }
    }

    /// A menu picker over fixed options that still shows a previously saved value not in the list.
    private func optionPicker(_ title: LocalizedStringKey, selection: Binding<Int>, options: [Int], label: @escaping (Int) -> String) -> some View {
        Picker(title, selection: selection) {
            ForEach(options, id: \.self) { Text(label($0)).tag($0) }
            if !options.contains(selection.wrappedValue) {
                Text(label(selection.wrappedValue)).tag(selection.wrappedValue)
            }
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            Picker("Phone", selection: $serial) {
                Text("Any Phone").tag("")
                if !runner.devices.isEmpty { Divider() }
                ForEach(runner.devices) { device in
                    Text(device.state == "device" ? device.serial : "\(device.serial) (\(device.state))")
                        .tag(device.serial)
                }
                // Keep a remembered serial selectable even while it's disconnected.
                if !serial.isEmpty && !runner.devices.contains(where: { $0.serial == serial }) {
                    Text("\(serial) (offline)").tag(serial)
                }
            }
            .pickerStyle(.menu)
            .frame(minWidth: 160)
            .help("Choose which phone to use")
        }

        ToolbarItem(placement: .navigation) {
            Button("Refresh", systemImage: "arrow.clockwise") {
                Task { await runner.refreshDevices() }
            }
            .help("Refresh connected phones")
        }

        ToolbarItem(placement: .primaryAction) {
            if runner.isRunning {
                Button("Stop", systemImage: "stop.fill") {
                    runner.stop()
                }
                .labelStyle(.titleAndIcon)
                .keyboardShortcut(".", modifiers: .command)
            } else {
                Button("Launch DeX", systemImage: "play.fill") {
                    runner.start(arguments: arguments)
                }
                .labelStyle(.titleAndIcon)
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(!canLaunch)
            }
        }

        ToolbarItem(placement: .primaryAction) {
            Button("Phone Setup", systemImage: "questionmark.circle") {
                setupTopic = .usb
            }
            .help("How to enable USB and Wi-Fi debugging on your Samsung phone")
        }

        ToolbarItem(placement: .primaryAction) {
            Button("Console", systemImage: "sidebar.trailing") {
                showConsole.toggle()
            }
            .help("Show scrcpy and adb output")
        }
    }

    // MARK: - Console

    private var console: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Console")
                    .font(.headline)
                Spacer()
                Button("Clear") { runner.clearLog() }
                    .controlSize(.small)
                    .disabled(runner.log.isEmpty)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Divider()

            ScrollViewReader { proxy in
                ScrollView {
                    Text(runner.log.isEmpty ? "No output yet." : runner.log)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(runner.log.isEmpty ? .secondary : .primary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                    Color.clear.frame(height: 1).id("end")
                }
                .onChange(of: runner.log) {
                    proxy.scrollTo("end", anchor: .bottom)
                }
            }
        }
    }

    // MARK: - Bindings

    /// Maps the width/height pair to a matching preset, or `nil` for a custom size.
    private var presetBinding: Binding<ResolutionPreset?> {
        Binding(
            get: { ResolutionPreset.all.first { $0.width == width && $0.height == height } },
            set: { preset in
                guard let preset else { return }
                width = preset.width
                height = preset.height
            }
        )
    }

    private var dpiSliderBinding: Binding<Double> {
        Binding(
            get: { Double(dpi) },
            // Snap to multiples of 10 without the visual tick marks a stepped slider draws.
            set: { dpi = Int(($0 / 10).rounded()) * 10 }
        )
    }

    /// Presents `--no-audio` as a positive toggle, which reads more naturally.
    private var forwardAudioBinding: Binding<Bool> {
        Binding(
            get: { !noAudio },
            set: { noAudio = !$0 }
        )
    }
}

/// The state of a debugging connection, shown in the Phone Status section.
enum ConnectionStatus: Equatable {
    case active(String)
    case attention(String)
    case inactive(String)

    var detail: String {
        switch self {
        case .active(let text), .attention(let text), .inactive(let text): text
        }
    }

    var color: Color {
        switch self {
        case .active: .green
        case .attention: .orange
        case .inactive: .secondary
        }
    }

    var label: String {
        switch self {
        case .active: "Active"
        case .attention: "Needs attention"
        case .inactive: "Inactive"
        }
    }
}

private struct StatusRow: View {
    let title: String
    let status: ConnectionStatus
    let showHelp: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(status.color)
                .frame(width: 8, height: 8)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(status.detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if case .active = status {
                Text("Active")
                    .foregroundStyle(.secondary)
            } else {
                Button("How to Enable") { showHelp() }
                    .controlSize(.small)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(status.label)
    }
}

#Preview {
    ContentView()
}
