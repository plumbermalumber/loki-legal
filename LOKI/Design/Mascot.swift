import SwiftUI

/// Zelda and Theodore, drawn from the real cats. Small, and only beside their own work:
/// Zelda where citations are checked, Theodore where AI writes. They blink now and then,
/// and tilt their heads while they're busy (not with Reduce Motion).
struct Mascot: View {
    enum Who {
        case zelda, theodore
        var name: String { self == .zelda ? "Zelda" : "Theodore" }
    }

    let who: Who
    var size: CGFloat = 24
    var busy = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var blink = false
    @State private var tilt = false

    var body: some View {
        Image(blink ? "\(who.name)Blink" : who.name)
            .renderingMode(.original)   // never tinted by a button's color
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: size, height: size)
            .rotationEffect(.degrees(busy && tilt && !reduceMotion ? (who == .zelda ? -7 : 7) : 0))
            .animation(busy && !reduceMotion ? .easeInOut(duration: 0.9).repeatForever(autoreverses: true) : .default, value: tilt)
            .onAppear { tilt = busy }
            .onChange(of: busy) { tilt = busy }
            .task {
                guard !reduceMotion else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(Double.random(in: busy ? 1.8...3.2 : 3.5...7)))
                    blink = true
                    try? await Task.sleep(for: .milliseconds(140))
                    blink = false
                }
            }
            .accessibilityHidden(true)
    }
}

/// "Theodore is reading…" with Theodore himself, head tilted, instead of a spinner.
struct MascotWorking: View {
    let who: Mascot.Who
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Mascot(who: who, size: 26, busy: true)
            Text(text).font(LokiFont.ui(13)).foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
