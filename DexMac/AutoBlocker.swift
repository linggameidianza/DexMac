import SwiftUI

/// How the user wants to handle Samsung's Auto Blocker while using DexMac.
///
/// Auto Blocker blocks commands sent over USB, so adb can't see the phone while it's on.
/// DexMac can't change it from the Mac, so this only controls the reminders DexMac shows.
enum AutoBlockerMode: String, CaseIterable, Identifiable {
    /// Turn it off only while using DexMac; remind the user to turn it back on afterwards.
    case temporary
    /// Leave it off; no reminders.
    case permanent

    var id: Self { self }

    var title: String {
        switch self {
        case .temporary: "Off only while using DexMac"
        case .permanent: "Keep off permanently"
        }
    }

    static let storageKey = "autoBlockerMode"
}

/// Explains what Auto Blocker is, how to check it, and the trade-offs of turning it off.
struct AutoBlockerGuide: View {
    @AppStorage(AutoBlockerMode.storageKey) private var mode: AutoBlockerMode = .temporary

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text("Auto Blocker is a Samsung security feature on One UI 6 and later. Among other things, it blocks commands sent over a USB cable, which stops adb and DexMac from seeing your phone.")
                .fixedSize(horizontal: false, vertical: true)

            GuideSection(title: "Check whether it's on") {
                GuideStep(number: 1, text: "Open Settings › Security and privacy.")
                GuideStep(number: 2, text: "Tap Auto Blocker. The switch at the top shows whether it's on.")
                GuideStep(number: 3, text: "Some phones list options such as Block commands by USB cable. You may be able to switch off only that option. If DexMac still can't see your phone, turn Auto Blocker off completely.")
            }

            GuideSection(title: "Choose how to turn it off") {
                Picker("Auto Blocker", selection: $mode) {
                    ForEach(AutoBlockerMode.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()

                Text(modeDescription)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            AutoBlockerCaution()
        }
    }

    private var modeDescription: String {
        switch mode {
        case .temporary:
            "Recommended. Turn Auto Blocker off before connecting. When you stop DeX, DexMac reminds you to turn it back on in Settings › Security and privacy › Auto Blocker."
        case .permanent:
            "Auto Blocker stays off and DexMac won't remind you. This is convenient if you use DeX every day, but your phone stays less protected the whole time."
        }
    }
}

/// The risks of turning Auto Blocker off, with advice for staying safe.
struct AutoBlockerCaution: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("While Auto Blocker is off", systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundStyle(.orange)

            VStack(alignment: .leading, spacing: 4) {
                Text("• Computers and chargers can send commands to your phone over USB.")
                Text("• Apps can be installed from sources other than Galaxy Store and Google Play.")
                Text("• Samsung's protection against harmful images in messaging apps may be off.")
            }
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

            Text("Only connect to computers you trust, avoid public USB charging ports, and turn USB debugging off when you're not using DeX.")
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.orange.opacity(0.08), in: .rect(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(.orange.opacity(0.3))
        }
    }
}

private struct GuideSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
            content
        }
    }
}

private struct GuideStep: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(verbatim: "\(number).")
                .monospacedDigit()
                .foregroundStyle(.secondary)
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

#Preview {
    AutoBlockerGuide()
        .padding(24)
        .frame(width: 540)
}
