import SwiftUI

/// Step-by-step instructions for preparing a Samsung phone for USB and Wi-Fi debugging.
struct SetupGuideView: View {
    enum Topic: String, CaseIterable, Identifiable {
        case usb = "USB Debugging"
        case wifi = "Wi-Fi Debugging"
        case autoBlocker = "Auto Blocker"
        var id: Self { self }
    }

    struct Step: Identifiable {
        let title: String
        let detail: String
        var id: String { title }
    }

    @Environment(\.dismiss) private var dismiss
    @State var topic: Topic = .usb

    private let usbSteps: [Step] = [
        .init(title: "Check your One UI version",
              detail: "Go to Settings › About phone › Software information. DeX on a virtual display needs One UI 8 (Android 16) or later."),
        .init(title: "Turn off Auto Blocker",
              detail: "Go to Settings › Security and privacy › Auto Blocker and switch it off. While it's on, Samsung blocks USB commands and adb can't connect. See the Auto Blocker tab for the risks and how to turn it back on."),
        .init(title: "Unlock Developer options",
              detail: "Go to Settings › About phone › Software information and tap Build number seven times. Enter your PIN when asked. You'll see \u{201C}Developer mode has been turned on.\u{201D}"),
        .init(title: "Turn on USB debugging",
              detail: "Go to Settings › Developer options (at the bottom of the Settings list) and switch on USB debugging."),
        .init(title: "Connect and allow this Mac",
              detail: "Plug the phone into your Mac with a USB cable that carries data. Unlock the phone, select \u{201C}Always allow from this computer\u{201D}, and tap Allow."),
        .init(title: "Find your phone in DexMac",
              detail: "Click Refresh in the toolbar. Your phone should appear in the phone menu. If it says \u{201C}unauthorized\u{201D}, unplug it, plug it back in, and accept the prompt again."),
    ]

    private let wifiSteps: [Step] = [
        .init(title: "Set up USB debugging first",
              detail: "Wi-Fi debugging is turned on over a cable, so finish the USB steps and keep the phone plugged in."),
        .init(title: "Join the same network",
              detail: "Make sure your Mac and your phone are connected to the same Wi-Fi network."),
        .init(title: "Enable Wi-Fi debugging",
              detail: "In DexMac, click Enable Wi-Fi Debugging. The phone switches to network mode and its address is filled in for you."),
        .init(title: "If the address stays empty",
              detail: "On the phone, go to Settings › Connections › Wi-Fi, tap the settings icon next to your network, and note the IP address. Enter it in DexMac as 192.168.x.x:5555."),
        .init(title: "Unplug and connect",
              detail: "Disconnect the cable and click Connect. The phone appears in the phone menu with its network address."),
        .init(title: "After a restart",
              detail: "Your phone turns Wi-Fi debugging off when it restarts. Plug it in and click Enable Wi-Fi Debugging again."),
    ]

    private var steps: [Step] {
        topic == .usb ? usbSteps : wifiSteps
    }

    @ViewBuilder
    private var topicContent: some View {
        if topic == .autoBlocker {
            AutoBlockerGuide()
        } else {
            VStack(alignment: .leading, spacing: 18) {
                ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                    StepRow(number: index + 1, step: step)
                }
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Phone Setup")
                    .font(.title2.weight(.semibold))
                Text("Your Samsung phone needs to allow debugging before DexMac can start DeX. You only need to do this once.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Picker("Topic", selection: $topic) {
                    ForEach(Topic.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .padding(.top, 4)
            }
            .padding([.horizontal, .top], 24)
            .padding(.bottom, 16)

            Divider()

            ScrollView {
                topicContent
                    .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Divider()

            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .frame(width: 580, height: 640)
    }
}

private struct StepRow: View {
    let number: Int
    let step: SetupGuideView.Step

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Text(verbatim: "\(number)")
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 24, height: 24)
                .background(.quaternary, in: .circle)

            VStack(alignment: .leading, spacing: 4) {
                Text(step.title)
                    .font(.headline)
                Text(step.detail)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

#Preview {
    SetupGuideView()
}
