import SwiftUI

/// Settings, Appearance: how much Liquid Glass LOKI uses.
///  - Paper: the original look. Solid paper cards with fine rules.
///  - Glass: every card, post and panel becomes Liquid Glass, tinted with LOKI's paper so text stays crisp.
///  - Living glass: Glass, over a slow ink wash of brass and Federal blue that the glass bends and catches.
/// Reduce Transparency (in the iPhone's Accessibility settings) always wins and shows Paper.
enum GlassStyle: Int, CaseIterable, Identifiable {
    case paper = 0, glass = 1, living = 2

    static let key = "appearance.glass"
    static let defaultValue = GlassStyle.glass.rawValue

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .paper: "Paper"
        case .glass: "Glass"
        case .living: "Living glass"
        }
    }

    var detail: String {
        switch self {
        case .paper: "The original look: solid paper cards with fine rules. Calm and plain."
        case .glass: "Cards, posts and panels become Liquid Glass, tinted with LOKI's paper so text stays crisp. Touch a post and it responds."
        case .living: "Glass over a slow ink wash of brass and Federal blue that the glass bends and catches. Still when Reduce Motion is on."
        }
    }

    static func effective(_ raw: Int, reduceTransparency: Bool) -> GlassStyle {
        reduceTransparency ? .paper : (GlassStyle(rawValue: raw) ?? .glass)
    }
}

/// A card, post or panel surface: paper or Liquid Glass, depending on Appearance.
struct LokiSurface: ViewModifier {
    var radius: CGFloat = 14
    var interactive = false
    /// An optional colored edge, for cards that stand out (like the Argument of the day).
    var rim: Color? = nil
    @AppStorage(GlassStyle.key) private var raw = GlassStyle.defaultValue
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let style = GlassStyle.effective(raw, reduceTransparency: reduceTransparency)
        if style == .paper {
            let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
            content
                .background(Color.lokiSurface, in: shape)
                .overlay(shape.stroke(rim ?? Color.lokiLine, lineWidth: rim == nil ? 1 : 1.5))
        } else {
            // A touch rounder than paper, and tinted with paper so ink reads clearly on it.
            let shape = RoundedRectangle(cornerRadius: radius + 6, style: .continuous)
            let tint = Color.lokiSurface.opacity(style == .living ? 0.45 : 0.3)
            content
                .glassEffect(interactive ? .regular.tint(tint).interactive() : .regular.tint(tint), in: shape)
                .overlay { if let rim { shape.stroke(rim.opacity(0.55), lineWidth: 1.2) } }
        }
    }
}

extension View {
    func lokiSurface(radius: CGFloat = 14, interactive: Bool = false, rim: Color? = nil) -> some View {
        modifier(LokiSurface(radius: radius, interactive: interactive, rim: rim))
    }

    /// The page behind everything: plain paper, or the living ink wash.
    func lokiBackdrop() -> some View {
        background { Backdrop().ignoresSafeArea() }
    }
}

/// What sits behind each screen.
struct Backdrop: View {
    @AppStorage(GlassStyle.key) private var raw = GlassStyle.defaultValue
    @AppStorage(A11y.reduceMotion) private var appReduceMotion = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion

    var body: some View {
        if GlassStyle.effective(raw, reduceTransparency: reduceTransparency) == .living {
            InkWash(moving: !(appReduceMotion || systemReduceMotion))
        } else {
            Color.lokiBackground
        }
    }
}

/// A slow, quiet wash of brass and Federal blue on paper. It drifts about once a minute,
/// redrawn only a few times a second, so it costs very little battery.
struct InkWash: View {
    var moving = true

    private static let paper = Color.lokiBackground
    private static let brass = Color.lokiBackground.mix(with: .lokiBrass, by: 0.22)
    private static let blue = Color.lokiBackground.mix(with: .lokiAccent, by: 0.16)
    private static let deep = Color.lokiBackground.mix(with: .lokiAccent, by: 0.08)

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 8.0, paused: !moving)) { context in
            let t = moving ? context.date.timeIntervalSinceReferenceDate : 0
            let a = Float(sin(t / 9)), b = Float(cos(t / 13)), c = Float(sin(t / 17 + 1))
            MeshGradient(
                width: 3, height: 3,
                points: [
                    [0, 0], [0.5 + 0.12 * a, 0], [1, 0],
                    [0, 0.45 + 0.1 * b], [0.5 + 0.16 * b, 0.5 + 0.14 * c], [1, 0.55 - 0.1 * a],
                    [0, 1], [0.5 - 0.12 * c, 1], [1, 1],
                ],
                colors: [
                    Self.paper, Self.brass, Self.paper,
                    Self.deep, Self.paper, Self.blue,
                    Self.brass, Self.paper, Self.deep,
                ],
                smoothsColors: true)
        }
        .accessibilityHidden(true)
    }
}

/// Settings, Appearance.
struct AppearanceSettings: View {
    @AppStorage(GlassStyle.key) private var raw = GlassStyle.defaultValue
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        VStack(spacing: 18) {
            Card {
                SectionLabel(text: "Liquid Glass")
                Text("Choose how much of Apple's Liquid Glass LOKI uses. It changes every card, post and panel in the app.")
                    .font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    ForEach(GlassStyle.allCases) { style in tile(style) }
                }
                Text(GlassStyle(rawValue: raw)?.detail ?? "")
                    .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
                if reduceTransparency {
                    Label("Reduce Transparency is on in your iPhone's Accessibility settings, so LOKI shows Paper.", systemImage: "info.circle")
                        .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiWarn)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Card {
                SectionLabel(text: "Works with your iPhone")
                Text("LOKI's glass also follows the Liquid Glass look you pick for the whole iPhone (Clear or Tinted, in Settings, Display & Brightness), and Reduce Transparency and Reduce Motion in Accessibility.")
                    .font(LokiFont.ui(14)).foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// A tiny live preview of each style.
    private func tile(_ style: GlassStyle) -> some View {
        let selected = raw == style.rawValue
        return Button {
            withAnimation(.smooth(duration: 0.35)) { raw = style.rawValue }
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    if style == .living { InkWash(moving: false) } else { Color.lokiBackground }
                    VStack(alignment: .leading, spacing: 4) {
                        Capsule().fill(Color.lokiInk.opacity(0.7)).frame(width: 34, height: 4)
                        Capsule().fill(Color.lokiInk.opacity(0.35)).frame(width: 46, height: 3)
                        Capsule().fill(Color.lokiInk.opacity(0.35)).frame(width: 28, height: 3)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .modifier(PreviewSurface(style: style))
                    .padding(10)
                }
                .frame(height: 86)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(selected ? Color.lokiAccent : Color.lokiLine, lineWidth: selected ? 2.5 : 1))
                Text(style.title)
                    .font(selected ? LokiFont.uiBold(13, relativeTo: .footnote) : LokiFont.ui(13, relativeTo: .footnote))
                    .foregroundStyle(selected ? Color.lokiAccent : Color.lokiInk)
            }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .accessibilityLabel(style.title)
        .accessibilityHint(style.detail)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct PreviewSurface: ViewModifier {
    let style: GlassStyle
    func body(content: Content) -> some View {
        if style == .paper {
            content
                .background(Color.lokiSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Color.lokiLine, lineWidth: 1))
        } else {
            content.glassEffect(.regular.tint(Color.lokiSurface.opacity(0.35)), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
    }
}
