import SwiftUI

@main
struct PuzzleApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        #if os(macOS)
        .defaultSize(width: 1280, height: 860)
        #endif
    }
}
