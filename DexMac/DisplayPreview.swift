import SwiftUI

/// A scale drawing of the DeX virtual display.
///
/// Android lays out UI in density-independent pixels (dp), where 1 dp = dpi / 160 px.
/// The taskbar and sample window are drawn at fixed dp sizes, so raising the DPI makes
/// them visibly grow, and lowering it frees up desktop space.
struct DisplayPreview: View {
    let width: Int
    let height: Int
    let dpi: Int

    private let taskbarHeightDP: CGFloat = 48
    private let windowSizeDP = CGSize(width: 720, height: 480)

    private var pxPerDP: CGFloat { CGFloat(max(dpi, 1)) / 160 }
    private var aspect: CGFloat { CGFloat(max(width, 1)) / CGFloat(max(height, 1)) }

    var body: some View {
        Canvas { context, size in
            let scale = size.width / CGFloat(max(width, 1))
            let bounds = CGRect(origin: .zero, size: size)

            context.fill(Path(bounds), with: .color(Color(white: 0.13)))

            // Sample app window, centered above the taskbar.
            let taskbarHeight = min(taskbarHeightDP * pxPerDP * scale, size.height * 0.5)
            let windowWidth = min(windowSizeDP.width * pxPerDP * scale, size.width * 0.92)
            let windowHeight = min(windowSizeDP.height * pxPerDP * scale, (size.height - taskbarHeight) * 0.9)
            let windowRect = CGRect(
                x: (size.width - windowWidth) / 2,
                y: (size.height - taskbarHeight - windowHeight) / 2,
                width: windowWidth,
                height: windowHeight
            )
            let titleBarHeight = min(32 * pxPerDP * scale, windowHeight * 0.3)
            let corner = max(2, 8 * pxPerDP * scale)

            context.fill(Path(roundedRect: windowRect, cornerRadius: corner), with: .color(Color(white: 0.92)))
            context.fill(
                Path(roundedRect: CGRect(x: windowRect.minX, y: windowRect.minY, width: windowRect.width, height: titleBarHeight),
                     cornerRadii: .init(topLeading: corner, topTrailing: corner)),
                with: .color(Color(white: 0.82))
            )

            // Taskbar with a few app icons.
            let taskbar = CGRect(x: 0, y: size.height - taskbarHeight, width: size.width, height: taskbarHeight)
            context.fill(Path(taskbar), with: .color(Color(white: 0.22)))
            let iconSize = taskbarHeight * 0.55
            let spacing = iconSize * 0.5
            for index in 0..<6 {
                let x = taskbarHeight * 0.4 + CGFloat(index) * (iconSize + spacing)
                guard x + iconSize < size.width else { break }
                let icon = CGRect(x: x, y: taskbar.midY - iconSize / 2, width: iconSize, height: iconSize)
                context.fill(Path(ellipseIn: icon), with: .color(Color(white: index == 0 ? 0.75 : 0.45)))
            }
        }
        .aspectRatio(aspect, contentMode: .fit)
        .clipShape(.rect(cornerRadius: 4))
        .padding(6)
        .background(.black, in: .rect(cornerRadius: 9))
        .accessibilityElement()
        .accessibilityLabel("Preview of a \(width) by \(height) display at \(dpi) DPI")
    }
}

#Preview {
    VStack(spacing: 20) {
        DisplayPreview(width: 1920, height: 1080, dpi: 160)
        DisplayPreview(width: 2560, height: 1440, dpi: 240)
    }
    .frame(width: 320)
    .padding()
}
