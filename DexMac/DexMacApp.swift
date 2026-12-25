import SwiftUI

@main struct DexMacApp: App {
    var body: some Scene {
        Window("DexMac", id: "main") {
            ContentView()
        }
        .windowResizability(.contentMinSize)
        .defaultSize(width: 960, height: 680)
    }
}
