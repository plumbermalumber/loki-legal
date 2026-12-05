import SwiftUI

/// LOKI uses Apple's Liquid Glass across the app, and follows the iPhone's own settings for it:
///  - Settings, Display & Brightness, Liquid Glass (Clear or Tinted) changes how all of it looks.
///  - Settings, Accessibility, Display & Text Size, Reduce Transparency turns it into solid paper.
/// There's no separate LOKI setting, so LOKI always matches the rest of the iPhone.
///
/// Glass needs something behind it to bend and catch, so every screen sits on a soft, still
/// wash of brass and Federal blue rather than flat paper.

/// A card, post or panel surface.
struct LokiSurface: ViewModifier {
    var radius: CGFloat = 14
    var interactive = false
    /// An optional colored edge, for cards that stand out (like the Argument of the day).
    var rim: Color? = nil
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
            content
                .background(Color.lokiSurface, in: shape)
                .overlay(shape.stroke(rim ?? Color.lokiLine, lineWidth: rim == nil ? 1 : 1.5))
        } else {
            // Rounder than paper, with only a light paper tint so the glass itself shows.
            let shape = RoundedRectangle(cornerRadius: radius + 8, style: .continuous)
            let tint = Color.lokiSurface.opacity(0.12)
            content
                .glassEffect(interactive ? .regular.tint(tint).interactive() : .regular.tint(tint), in: shape)
                .overlay {
                    if let rim {
                        shape.stroke(rim.opacity(0.55), lineWidth: 1.2)
                    } else if ThemeStore.shared.theme.future {
                        // Futuristic themes: a thin edge of the theme's two lights.
                        let t = ThemeStore.shared.theme
                        shape.stroke(LinearGradient(colors: [t.glowA.opacity(0.5), t.glowB.opacity(0.5)],
                                                    startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                    }
                }
        }
    }
}

/// Smaller glass for controls: round buttons, search and message boxes, text fields.
struct LokiGlass<S: Shape>: ViewModifier {
    let shape: S
    var interactive = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(Color.lokiSurface, in: shape)
                .overlay(shape.stroke(Color.lokiLine, lineWidth: 1))
        } else {
            content.glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
        }
    }
}

extension View {
    func lokiSurface(radius: CGFloat = 14, interactive: Bool = false, rim: Color? = nil) -> some View {
        modifier(LokiSurface(radius: radius, interactive: interactive, rim: rim))
    }

    func lokiGlass<S: Shape>(_ shape: S, interactive: Bool = false) -> some View {
        modifier(LokiGlass(shape: shape, interactive: interactive))
    }

    /// The page behind everything.
    func lokiBackdrop() -> some View {
        background { Backdrop().ignoresSafeArea() }
    }
}

/// What sits behind each screen: a soft, still wash for the glass to catch, or plain paper
/// when Reduce Transparency is on.
struct Backdrop: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        if reduceTransparency {
            Color.lokiBackground
        } else {
            Wash()
        }
    }
}

/// A quiet wash of the theme's two lights and its accent on the page. It stays still, except in
/// futuristic themes, where the light drifts slowly (never with Reduce Motion or Low Power Mode).
struct Wash: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if ThemeStore.shared.theme.future && !reduceMotion && !ProcessInfo.processInfo.isLowPowerModeEnabled {
            TimelineView(.animation(minimumInterval: 1.0 / 15)) { context in
                mesh(drift: context.date.timeIntervalSinceReferenceDate)
            }
        } else {
            mesh(drift: nil)
        }
    }

    @ViewBuilder
    private func mesh(drift: Double?) -> some View {
        let t = ThemeStore.shared.theme
        // The middle point circles slowly (about once a minute) when drifting.
        let d = drift.map { $0 * 2 * .pi / 60 } ?? 0
        let mx = Float(0.6 + (drift == nil ? 0 : 0.12 * cos(d)))
        let my = Float(0.55 + (drift == nil ? 0 : 0.1 * sin(d)))
        let paper = t.background
        let a = paper.mix(with: t.glowA, by: t.glowAStrength)
        let b = paper.mix(with: t.glowB, by: t.glowBStrength)
        let blue = paper.mix(with: t.accent, by: t.fresh ? 0.08 : 0.2)
        let deep = paper.mix(with: t.accent, by: t.fresh ? 0.04 : 0.1)
        MeshGradient(
            width: 3, height: 3,
            points: [
                [0, 0], [0.55, 0], [1, 0],
                [0, 0.45], [mx, my], [1, 0.5],
                [0, 1], [0.45, 1], [1, 1],
            ],
            colors: t.fresh
                // Fresh themes: one light top left, the other lower right.
                ? [a, a.mix(with: paper, by: 0.5), paper,
                   deep, t.future ? paper.mix(with: t.glowB, by: t.glowBStrength * 0.6) : paper, b,
                   paper, b.mix(with: paper, by: 0.4), b]
                : [a, b, paper,
                   deep, paper, blue,
                   b, paper, deep],
            smoothsColors: true)
            .accessibilityHidden(true)
    }
}

/// Settings, Liquid Glass: explains that LOKI follows the iPhone, with a live sample.
struct AppearanceSettings: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                Wash()
                VStack(alignment: .leading, spacing: 6) {
                    Text("A sample card").font(LokiFont.uiBold(16, relativeTo: .headline)).foregroundStyle(Color.lokiInk)
                    Text("Cards, posts, buttons and boxes all look like this.")
                        .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .lokiSurface(interactive: true)
                .padding(18)
            }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .accessibilityHidden(true)

            Card {
                SectionLabel(text: "Matches your iPhone")
                Text("LOKI uses Apple's Liquid Glass throughout, and follows your iPhone's setting for it, so it always matches your other apps.")
                    .font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
                    .fixedSize(horizontal: false, vertical: true)
                step("To change the look", "iPhone Settings, Display & Brightness, Liquid Glass: Clear or Tinted.")
                step("To turn glass off", "iPhone Settings, Accessibility, Display & Text Size, Reduce Transparency. LOKI then shows solid paper.")
                if reduceTransparency {
                    Label("Reduce Transparency is on, so LOKI is showing solid paper.", systemImage: "info.circle")
                        .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiWarn)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func step(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiInk)
            Text(detail).font(LokiFont.ui(14)).foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A choice chip: glass, with a light wash and thin rule of LOKI green when chosen.
struct LokiChip: ViewModifier {
    let selected: Bool

    func body(content: Content) -> some View {
        if selected {
            content
                .background(Color.lokiGreen.opacity(0.14), in: Capsule())
                .overlay(Capsule().stroke(Color.lokiGreen.opacity(0.55), lineWidth: 1))
                .lokiGlass(Capsule(), interactive: true)
        } else {
            content.lokiGlass(Capsule(), interactive: true)
        }
    }
}

/// LOKI's main action buttons: glass, with green words. Quiet, like the Import button.
struct LokiAction: ViewModifier {
    func body(content: Content) -> some View {
        content
            .buttonStyle(.glass)
            .tint(Color.lokiAccent)
            .foregroundStyle(Color.lokiAccent)
    }
}

extension View {
    func lokiAction() -> some View { modifier(LokiAction()) }
}

extension View {
    func lokiChip(selected: Bool) -> some View { modifier(LokiChip(selected: selected)) }
}
