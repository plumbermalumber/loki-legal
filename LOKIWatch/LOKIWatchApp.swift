import SwiftUI

/// LOKI on Apple Watch: tap, speak an idea, and it lands in My work on your iPhone.
@main
struct LOKIWatchApp: App {
    var body: some Scene {
        WindowGroup {
            IdeaCaptureView()
        }
    }
}
