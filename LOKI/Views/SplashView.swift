import SwiftUI

/// The opening moment: LOKI's letters settle into place, the rule draws, the meaning
/// appears, then the page lifts away into the app. Plain fade with Reduce Motion.
struct SplashView: View {
    let onFinish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @AppStorage(A11y.reduceMotion) private var appReduceMotion = false
    @State private var step = 0   // 0 hidden, 1 letters, 2 rule and tagline, 3 leaving

    private var reduce: Bool { systemReduceMotion || appReduceMotion }

    var body: some View {
        ZStack {
            Color.lokiBackground.ignoresSafeArea()
            RadialGradient(colors: [Color.lokiBrass.opacity(0.14), .clear], center: .center, startRadius: 10, endRadius: 320)
                .ignoresSafeArea()
                .opacity(step >= 1 ? 1 : 0)
                .animation(.easeOut(duration: 1.2), value: step)

            VStack(spacing: 16) {
                HStack(spacing: step >= 1 || reduce ? 12 : 30) {
                    ForEach(Array("LOKI".enumerated()), id: \.offset) { i, letter in
                        Text(String(letter))
                            .font(LokiFont.display(68, relativeTo: .largeTitle))
                            .foregroundStyle(Color.lokiInk)
                            .opacity(step >= 1 ? 1 : 0)
                            .offset(y: step >= 1 || reduce ? 0 : 14)
                            .blur(radius: step >= 1 || reduce ? 0 : 8)
                            .animation(reduce ? .easeOut(duration: 0.4) : .smooth(duration: 0.7).delay(Double(i) * 0.09), value: step)
                    }
                }
                .animation(reduce ? nil : .smooth(duration: 1.0), value: step)

                Rectangle()
                    .fill(Color.lokiBrass)
                    .frame(width: step >= 2 ? 140 : 0, height: 1.5)
                    .animation(reduce ? nil : .easeOut(duration: 0.7), value: step)

                Text("Lawyering, Opinions, Knowledge, Insight")
                    .font(LokiFont.serifItalic(17, relativeTo: .headline))
                    .foregroundStyle(Color.lokiMuted)
                    .opacity(step >= 2 ? 1 : 0)
                    .offset(y: step >= 2 || reduce ? 0 : 8)
                    .animation(.smooth(duration: 0.6), value: step)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("LOKI. Lawyering, Opinions, Knowledge, Insight.")
        }
        .scaleEffect(step >= 3 && !reduce ? 1.12 : 1)
        .blur(radius: step >= 3 && !reduce ? 14 : 0)
        .opacity(step >= 3 ? 0 : 1)
        .animation(.easeInOut(duration: reduce ? 0.3 : 0.6), value: step)
        .task {
            try? await Task.sleep(for: .milliseconds(80))
            step = 1
            try? await Task.sleep(for: .milliseconds(reduce ? 300 : 650))
            step = 2
            try? await Task.sleep(for: .milliseconds(reduce ? 2600 : 3400))
            step = 3
            try? await Task.sleep(for: .milliseconds(reduce ? 300 : 600))
            onFinish()
        }
    }
}
