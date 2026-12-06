import SwiftUI

/// The opening moment: LOKI's letters settle into place. A green flame sparks in the middle of
/// where the line under LOKI goes and burns outward both ways, leaving the gold line behind it,
/// then smokes out at the ends. A few sparks jump up into LOKI, and the flame climbs the letters
/// from the bottom, turning them green, until it smokes out at the top. Then the page lifts away
/// into the app. With Reduce Motion there's no flame: the line draws and the green fills in.
struct SplashView: View {
    let onFinish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @AppStorage(A11y.reduceMotion) private var appReduceMotion = false
    @State private var step = 0   // 0 hidden, 1 letters, 2 fire and tagline, 3 leaving
    /// How far LOKI green has risen up the letters, 0 to 1 (Reduce Motion only).
    @State private var fill: CGFloat = 0
    /// When the flame sparked. Everything about the fire runs from this moment.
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
        let green = Color.lokiGreen
        let gold = Color.lokiBrass
        ZStack {
            Color.lokiBackground.ignoresSafeArea()
            RadialGradient(colors: [Color.lokiBrass.opacity(0.14), .clear], center: .center, startRadius: 10, endRadius: 320)
                .ignoresSafeArea()
                .opacity(step >= 1 ? 1 : 0)
                .animation(.easeOut(duration: 1.2), value: step)

            VStack(spacing: 16) {
                letters
                    // Inside the letters: the green they turn, and the flame climbing them.
                    .overlay {
                        Group {
                            if reduce {
                                GeometryReader { g in
                                    Rectangle()
                                        .fill(green)
                                        .frame(height: g.size.height * fill)
                                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                                }
                            } else if let lit {
                                TimelineView(.animation(paused: step >= 3)) { tl in
                                    Canvas { ctx, size in
                                        Fire.lettersInside(&ctx, size: size, t: tl.date.timeIntervalSince(lit), green: green)
                                    }
                                }
                            }
                        }
                        .mask { letters }
                        .allowsHitTesting(false)
                    }
                    // Around the letters: the flame's glow and the smoke rising off the top.
                    .overlay {
                        if !reduce, let lit {
                            TimelineView(.animation(paused: step >= 3)) { tl in
                                Canvas { ctx, size in
                                    Fire.lettersOutside(&ctx, size: size, t: tl.date.timeIntervalSince(lit),
                                                        inset: CGSize(width: Fire.pad, height: Fire.above), green: green)
                                }
                            }
                            .padding(.horizontal, -Fire.pad)
                            .padding(.top, -Fire.above)
                            .allowsHitTesting(false)
                        }
                    }

                // The line under LOKI. With the flame, the fire draws it.
                ZStack {
                    if reduce {
                        Rectangle()
                            .fill(gold)
                            .frame(width: step >= 2 ? Fire.halfBar * 2 : 0, height: 1.5)
                            .animation(.easeOut(duration: 0.4), value: step)
                    }
                }
                .frame(width: Fire.halfBar * 2, height: 1.5)
                .overlay(alignment: .bottom) {
                    if !reduce, let lit {
                        TimelineView(.animation(paused: step >= 3)) { tl in
                            Canvas { ctx, size in
                                Fire.rule(&ctx, size: size, t: tl.date.timeIntervalSince(lit), green: green, gold: gold)
                            }
                        }
                        .frame(width: Fire.halfBar * 2 + 80, height: Fire.ruleHeight)
                        .offset(y: Fire.ruleBelow)
                        .allowsHitTesting(false)
                    }
                }

                Text("Lawyering, Opinions, Knowledge, Insight")
                    .font(LokiFont.serifItalic(17, relativeTo: .headline))
                    .foregroundStyle(Color.lokiMuted)
                    .opacity(step >= 2 ? 1 : 0)
                    .offset(y: step >= 2 || reduce ? 0 : 8)
                    .animation(.smooth(duration: 0.6).delay(reduce ? 0 : 0.5), value: step)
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
            if reduce {
                withAnimation(.easeOut(duration: 0.6)) { fill = 1 }
            } else {
                lit = .now
            }
            try? await Task.sleep(for: .milliseconds(reduce ? 2600 : Int(Fire.finished * 1000)))
            step = 3
            try? await Task.sleep(for: .milliseconds(reduce ? 300 : 600))
            onFinish()
        }
    }
}

/// The splash flame, drawn by hand. Each flame is a few hundred small blobs that rise, sway and
/// shrink; blurring them together and cutting at a threshold turns them into tongues of fire,
/// with a hotter, lighter core and a soft glow, and the oldest blobs drift off as smoke.
private enum Fire {
    // Where things sit.
    static let halfBar = 72.0        // half the line's width
    static let ruleHeight = 74.0     // the canvas around the line, tall enough to reach LOKI
    static let ruleBelow = 12.0      // how far that canvas hangs below the line
    static let pad = 24.0            // room around the letters for glow
    static let above = 70.0          // room above the letters for smoke

    // When things happen, in seconds after the spark.
    static let ruleDone = 1.0        // the flame reaches both ends of the line
    static let sparks = 0.8          // sparks jump up into LOKI
    static let climbStart = 1.05     // the flame catches the bottom of the letters
    static let climbEnd = 2.75       // and reaches the top
    static let finished = 3.6        // the last smoke has cleared

    struct Blob { var x, y, r, heat: Double }
    struct Puff { var x, y, r, alpha: Double }

    /// A steady pseudo-random number from 0 to 1, so every frame agrees.
    static func rand(_ i: Int, _ k: Int) -> Double {
        let v = sin(Double(i) * 12.9898 + Double(k) * 78.233) * 43_758.5453
        return v - v.rounded(.down)
    }

    static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    static func easeOut(_ x: Double) -> Double { 1 - pow(1 - clamp(x), 3) }
    static func easeInOut(_ x: Double) -> Double { let c = clamp(x); return c * c * (3 - 2 * c) }

    /// How far each burning end has travelled from the middle.
    static func front(_ t: Double) -> Double { halfBar * easeOut((t - 0.05) / (ruleDone - 0.1)) }

    /// How far up the letters the flame has climbed, 0 to 1.
    static func climb(_ t: Double) -> Double { easeInOut((t - climbStart) / (climbEnd - climbStart)) }

    // MARK: The line

    static func rule(_ ctx: inout GraphicsContext, size: CGSize, t: Double, green: Color, gold: Color) {
        let cx = Double(size.width) / 2
        let baseY = Double(size.height) - ruleBelow - 0.75
        let f = front(t)

        // The gold line the fire leaves behind.
        if f > 0.5 {
            ctx.fill(Path(CGRect(x: cx - f, y: baseY - 0.75, width: f * 2, height: 1.5)), with: .color(gold))
        }

        var blobs: [Blob] = []
        var puffs: [Puff] = []

        // The first spark: a small burst in the middle.
        for i in 0..<14 {
            let birth = Double(i) * 0.012
            let a = t - birth
            let life = 0.35 + 0.25 * rand(i, 1)
            guard a >= 0 else { continue }
            let x0 = cx + (rand(i, 2) - 0.5) * 10
            tongue(a: a, life: life, x0: x0, y0: baseY, size: 3.5 + 4 * rand(i, 3), rise: 70, seed: i,
                   blobs: &blobs, puffs: &puffs, smokes: rand(i, 4) < 0.3)
        }

        // Two burning ends running outward.
        let count = 120
        for i in 0..<count {
            let birth = 0.04 + Double(i) / Double(count) * (ruleDone - 0.02)
            let a = t - birth
            guard a >= 0 else { continue }
            let side: Double = i % 2 == 0 ? 1 : -1
            let x0 = cx + side * front(birth) + (rand(i, 5) - 0.5) * 5
            let life = 0.3 + 0.28 * rand(i, 6)
            // The last flames at each end burn down and smoke out.
            let atEnd = birth > ruleDone - 0.18
            tongue(a: a, life: life, x0: x0, y0: baseY, size: 2.6 + 3.6 * rand(i, 7), rise: 62, seed: i + 100,
                   blobs: &blobs, puffs: &puffs, smokes: atEnd || rand(i, 8) < 0.12)
        }

        smoke(&ctx, puffs)
        flames(&ctx, blobs, green: green)

        // Sparks jump from the middle of the line up into the bottom of LOKI.
        for j in 0..<6 {
            let start = sparks + Double(j) * 0.04
            let k = (t - start) / 0.28
            guard k > 0, k < 1 else { continue }
            let x0 = cx + (rand(j, 20) - 0.5) * 24
            let x1 = cx + (rand(j, 21) - 0.5) * 150
            let y1 = baseY - 30 - 14 * rand(j, 22)
            let e = k * k
            let p = CGPoint(x: x0 + (x1 - x0) * e, y: baseY + (y1 - baseY) * e - sin(k * .pi) * 8)
            let tail = CGPoint(x: p.x - (x1 - x0) * 0.08, y: p.y + 5)
            var line = Path()
            line.move(to: tail)
            line.addLine(to: p)
            ctx.stroke(line, with: .color(green.opacity(0.6 * (1 - k))), lineWidth: 1.2)
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 1.6, y: p.y - 1.6, width: 3.2, height: 3.2)),
                     with: .color(green.mix(with: .white, by: 0.5).opacity(1 - k * 0.6)))
        }
    }

    // MARK: The letters

    /// Inside the letters (masked to them): the green they turn, with the flame on its edge.
    static func lettersInside(_ ctx: inout GraphicsContext, size: CGSize, t: Double, green: Color) {
        let c = climb(t)
        guard c > 0 else { return }
        let burning = t < climbEnd
        let w = Double(size.width), h = Double(size.height)
        let edge = burning ? h * (1 - c) : -20

        // The green, with a flickering edge while it burns.
        var fillPath = Path()
        fillPath.move(to: CGPoint(x: 0, y: h))
        var x = 0.0
        while x <= w + 3 {
            let wave = burning ? sin(x * 0.11 + t * 9) * 2.2 + sin(x * 0.27 - t * 14) * 1.2 : 0
            fillPath.addLine(to: CGPoint(x: x, y: edge + wave + 3))
            x += 3
        }
        fillPath.addLine(to: CGPoint(x: w, y: h))
        fillPath.closeSubpath()
        ctx.fill(fillPath, with: .color(green))

        flames(&ctx, letterBlobs(size: size, t: t), green: green, glow: false)
    }

    /// Around the letters (not masked): the flame's soft glow and the smoke off the top.
    static func lettersOutside(_ ctx: inout GraphicsContext, size: CGSize, t: Double, inset: CGSize, green: Color) {
        let dx = Double(inset.width), dy = Double(inset.height)
        let inner = CGSize(width: Double(size.width) - dx * 2, height: Double(size.height) - dy)
        let blobs = letterBlobs(size: inner, t: t).map {
            Blob(x: $0.x + dx, y: $0.y + dy, r: $0.r, heat: $0.heat)
        }
        flames(&ctx, blobs, green: green, glowOnly: true)

        // When the flame reaches the top it goes out in a few wisps of smoke.
        var puffs: [Puff] = []
        for i in 0..<34 {
            let birth = climbEnd - 0.3 + Double(i) / 34 * 0.55
            let a = t - birth
            let life = 0.9 + 0.5 * rand(i, 40)
            guard a >= 0, a < life else { continue }
            let k = a / life
            let x0 = dx + rand(i, 41) * Double(inner.width)
            puffs.append(Puff(x: x0 + sin(a * 3 + Double(i)) * 6 * k,
                              y: dy + 6 - (26 + 14 * rand(i, 42)) * a,
                              r: 3 + 11 * k,
                              alpha: 0.26 * (1 - k) * min(1, a / 0.12)))
        }
        smoke(&ctx, puffs)
    }

    /// The flame along the climbing edge.
    static func letterBlobs(size: CGSize, t: Double) -> [Blob] {
        var blobs: [Blob] = []
        var unused: [Puff] = []
        let count = 260
        for i in 0..<count {
            let birth = climbStart + Double(i) / Double(count) * (climbEnd - climbStart + 0.1)
            let a = t - birth
            guard a >= 0 else { continue }
            let y0 = Double(size.height) * (1 - climb(birth)) + 4
            let x0 = rand(i, 30) * Double(size.width)
            let life = 0.24 + 0.22 * rand(i, 31)
            tongue(a: a, life: life, x0: x0, y0: y0, size: 3 + 4.5 * rand(i, 32), rise: 80, seed: i + 400,
                   blobs: &blobs, puffs: &unused, smokes: false)
        }
        return blobs
    }

    // MARK: Drawing

    /// One rising blob of flame. It sways, slows and shrinks as it cools, and may become smoke.
    static func tongue(a: Double, life: Double, x0: Double, y0: Double, size: Double, rise: Double, seed: Int,
                       blobs: inout [Blob], puffs: inout [Puff], smokes: Bool) {
        let speed = rise * (0.75 + 0.5 * rand(seed, 9))
        if a < life {
            let k = a / life
            let sway = sin(a * 11 + rand(seed, 10) * 6.28) * 2.6 * k
            blobs.append(Blob(x: x0 + sway,
                              y: y0 - speed * a - 25 * a * a,
                              r: size * pow(1 - k, 0.75) + 0.6,
                              heat: 1 - k))
        } else if smokes {
            let s = a - life
            let sLife = 0.8 + 0.4 * rand(seed, 11)
            guard s < sLife else { return }
            let k = s / sLife
            puffs.append(Puff(x: x0 + sin(s * 3 + Double(seed)) * 5 * k,
                              y: y0 - speed * life - 25 * life * life - 22 * s,
                              r: 2.5 + 9 * k,
                              alpha: 0.22 * (1 - k)))
        }
    }

    /// Glow, body and hot core, each from the same blobs.
    static func flames(_ ctx: inout GraphicsContext, _ blobs: [Blob], green: Color,
                       glow: Bool = true, glowOnly: Bool = false) {
        guard !blobs.isEmpty else { return }
        if glow {
            ctx.drawLayer { l in
                l.addFilter(.blur(radius: 9))
                for b in blobs {
                    l.fill(circle(b.x, b.y, b.r * 2), with: .color(green.opacity(0.22 * b.heat)))
                }
            }
        }
        guard !glowOnly else { return }
        // Body: blobs melt together into tongues.
        ctx.drawLayer { l in
            l.addFilter(.alphaThreshold(min: 0.42, color: green))
            l.addFilter(.blur(radius: 3.2))
            for b in blobs { l.fill(circle(b.x, b.y, b.r), with: .color(.black)) }
        }
        // Core: the hottest part, lighter.
        let hot = green.mix(with: .white, by: 0.55)
        ctx.drawLayer { l in
            l.addFilter(.alphaThreshold(min: 0.5, color: hot))
            l.addFilter(.blur(radius: 2.6))
            for b in blobs where b.heat > 0.4 {
                l.fill(circle(b.x, b.y + b.r * 0.25, b.r * 0.6), with: .color(.black))
            }
        }
    }

    static func smoke(_ ctx: inout GraphicsContext, _ puffs: [Puff]) {
        guard !puffs.isEmpty else { return }
        ctx.drawLayer { l in
            l.addFilter(.blur(radius: 4))
            for p in puffs {
                l.fill(circle(p.x, p.y, p.r), with: .color(Color.gray.opacity(p.alpha)))
            }
        }
    }

    static func circle(_ x: Double, _ y: Double, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }
}
