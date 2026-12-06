import SwiftUI

/// The opening moment: LOKI's letters settle into place, the gold rule draws and catches a
/// soft green flame, the flame climbs into LOKI and turns it green, then the page lifts away
/// into the app. No flame with Reduce Motion: the green simply fills in.
struct SplashView: View {
    let onFinish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @AppStorage(A11y.reduceMotion) private var appReduceMotion = false
    @State private var step = 0   // 0 hidden, 1 letters, 2 rule and tagline, 3 leaving
    /// How far LOKI green has risen up the letters, 0 to 1 (Reduce Motion only).
    @State private var fill: CGFloat = 0
    /// When the rule caught fire. The flame and the green climbing LOKI run from this.
    @State private var lit: Date?

    private var reduce: Bool { systemReduceMotion || appReduceMotion }

    private var letters: some View {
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
    }

    var body: some View {
        ZStack {
            Color.lokiBackground.ignoresSafeArea()
            RadialGradient(colors: [Color.lokiBrass.opacity(0.14), .clear], center: .center, startRadius: 10, endRadius: 320)
                .ignoresSafeArea()
                .opacity(step >= 1 ? 1 : 0)
                .animation(.easeOut(duration: 1.2), value: step)

            VStack(spacing: 16) {
                letters
                    // The flame climbs from the rule into LOKI and leaves it green.
                    .overlay {
                        Group {
                            if reduce {
                                GeometryReader { g in
                                    Rectangle()
                                        .fill(Color.lokiGreen)
                                        .frame(height: g.size.height * fill)
                                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                                }
                            } else if let lit {
                                TimelineView(.animation(paused: step >= 3)) { tl in
                                    Canvas { ctx, size in
                                        Flame.fill(in: &ctx, size: size, t: tl.date.timeIntervalSince(lit))
                                    }
                                }
                            }
                        }
                        .mask { letters }
                        .allowsHitTesting(false)
                    }

                Rectangle()
                    .fill(Color.lokiBrass)
                    .frame(width: step >= 2 ? 140 : 0, height: 1.5)
                    // A soft green flame runs along the gold as it stretches out.
                    .overlay(alignment: .bottom) {
                        if !reduce, let lit {
                            TimelineView(.animation(paused: step >= 3)) { tl in
                                Canvas { ctx, size in
                                    Flame.rule(in: &ctx, size: size, t: tl.date.timeIntervalSince(lit))
                                }
                            }
                            .frame(height: 26)
                            .offset(y: 1)
                            .allowsHitTesting(false)
                        }
                    }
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
            if reduce { withAnimation(.easeOut(duration: 0.6)) { fill = 1 } }
            try? await Task.sleep(for: .milliseconds(reduce ? 300 : 650))
            step = 2
            lit = .now
            try? await Task.sleep(for: .milliseconds(reduce ? 2600 : 3400))
            step = 3
            try? await Task.sleep(for: .milliseconds(reduce ? 300 : 600))
            onFinish()
        }
    }
}

/// The splash flame, drawn by hand so it stays subtle: small flickering tongues of LOKI green.
private enum Flame {
    static let catchUp = 0.55     // seconds before the flame reaches LOKI
    static let climb = 2.3        // seconds for the green to climb to the top of LOKI

    /// Tongues along the gold rule. They flare up, then calm to a low flicker.
    static func rule(in ctx: inout GraphicsContext, size: CGSize, t: Double) {
        guard size.width > 2 else { return }
        let flare = min(1, t / 0.35) * (t < 2.6 ? 1 : max(0.35, 1 - (t - 2.6) * 0.8))
        let count = max(3, Int(size.width / 9))
        let base = size.height
        for i in 0..<count {
            let x = (Double(i) + 0.5) / Double(count) * size.width
            let seed = Double(i) * 1.7
            let flicker = 0.55 + 0.45 * sin(t * (9 + seed.truncatingRemainder(dividingBy: 4)) + seed)
            let h = (8 + 12 * abs(sin(seed * 3.1))) * flicker * flare
            let w = 3.2 + 1.6 * sin(seed)
            let sway = sin(t * 6 + seed) * 2.2
            tongue(&ctx, x: x, base: base, width: w, height: h, sway: sway, alpha: 0.75)
        }
    }

    /// The green climbing LOKI: a flickering flame edge rising from the bottom of the letters.
    static func fill(in ctx: inout GraphicsContext, size: CGSize, t: Double) {
        let raw = min(1, max(0, (t - catchUp) / climb))
        guard raw > 0 else { return }
        let p = raw * raw * (3 - 2 * raw)                  // ease in and out
        let burning = raw < 1
        let edge = burning ? size.height * (1 - p) : -12
        var path = Path()
        path.move(to: CGPoint(x: 0, y: size.height))
        var x: Double = 0
        while x <= size.width + 4 {
            let wave = sin(x * 0.09 + t * 8) * 3 + sin(x * 0.21 - t * 13) * 1.6
            path.addLine(to: CGPoint(x: x, y: edge + (burning ? wave : 0)))
            x += 4
        }
        path.addLine(to: CGPoint(x: size.width, y: size.height))
        path.closeSubpath()
        ctx.fill(path, with: .color(.lokiGreen))
        // Little tongues lick up from the rising edge.
        guard burning else { return }
        let count = max(4, Int(size.width / 14))
        for i in 0..<count {
            let seed = Double(i) * 2.3
            let cx = (Double(i) + 0.5) / Double(count) * size.width
            let h = (6 + 8 * abs(sin(seed))) * (0.5 + 0.5 * sin(t * 10 + seed)) * (1 - raw * 0.6)
            tongue(&ctx, x: cx, base: edge + 3, width: 4, height: h, sway: sin(t * 7 + seed) * 2, alpha: 0.6)
        }
    }

    private static func tongue(_ ctx: inout GraphicsContext, x: Double, base: Double, width: Double,
                               height: Double, sway: Double, alpha: Double) {
        guard height > 0.5 else { return }
        var p = Path()
        p.move(to: CGPoint(x: x - width, y: base))
        p.addQuadCurve(to: CGPoint(x: x + sway, y: base - height),
                       control: CGPoint(x: x - width * 0.9, y: base - height * 0.55))
        p.addQuadCurve(to: CGPoint(x: x + width, y: base),
                       control: CGPoint(x: x + width * 0.9, y: base - height * 0.55))
        p.closeSubpath()
        ctx.fill(p, with: .linearGradient(
            Gradient(colors: [Color.lokiGreen.opacity(alpha), Color.lokiGreen.opacity(0)]),
            startPoint: CGPoint(x: x, y: base), endPoint: CGPoint(x: x + sway, y: base - height)))
    }
}
