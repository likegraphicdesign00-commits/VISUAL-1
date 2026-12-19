import SwiftUI

@main
struct DJVisualPackApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 780, minHeight: 540)
                .preferredColorScheme(.dark)
        }
        .windowStyle(.titleBar)
    }
}
