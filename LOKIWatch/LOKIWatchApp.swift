import SwiftUI

/// LOKI on Apple Watch: speak to Theodore. He runs on your iPhone.
@main
struct LOKIWatchApp: App {
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                TheodoreWatchView()
            }
        }
    }
}
