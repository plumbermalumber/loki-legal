import SwiftUI
import Observation

/// One look for the whole app. Parchment is the default. Classic themes keep LOKI's serif type;
/// fresh themes use rounded type and stronger light.
struct LokiTheme: Identifiable, Sendable {
    let id: String
    let name: String
    let blurb: String
    /// Rounded type throughout (Atkinson Hyperlegible) instead of Caslon and Franklin.
    let fresh: Bool
    /// nil follows the iPhone's light or dark setting; otherwise the theme is always one or the other.
    let scheme: ColorScheme?

    let background: Color
    let surface: Color
    let ink: Color
    let muted: Color
    let line: Color
    let accent: Color
    let accentInk: Color
    let brass: Color
    let ok: Color
    let warn: Color
    let green: Color

    /// The two soft lights in the background wash, and how strong each is.
    let glowA: Color
    let glowAStrength: Double
    let glowB: Color
    let glowBStrength: Double

    // MARK: Classic

    static let parchment = LokiTheme(
        id: "parchment", name: "Parchment", blurb: "Paper, ink, brass and a touch of green. Follows your iPhone's light or dark setting.",
        fresh: false, scheme: nil,
        background: Color(light: 0xF2EBDC, dark: 0x1B1915),
        surface: Color(light: 0xFAF6EC, dark: 0x232019),
        ink: Color(light: 0x2A251F, dark: 0xEBE2CD),
        muted: Color(light: 0x6C6150, dark: 0xA59A83, highLight: 0x3E372D, highDark: 0xD9CFB9),
        line: Color(light: 0xDCD0B8, dark: 0x3A352B, highLight: 0x9A8C70, highDark: 0x706652),
        accent: Color(light: 0x2C4A6E, dark: 0x93B1D5),
        accentInk: Color(light: 0xFAF6EC, dark: 0x1B1915),
        brass: Color(light: 0x9A7A34, dark: 0xCDAD63),
        ok: Color(light: 0x4B6A3A, dark: 0x9DBD86),
        warn: Color(light: 0x8F6313, dark: 0xD8AD5B),
        green: Color(light: 0x3E7A5E, dark: 0x7FB69B),
        glowA: Color(light: 0x3E7A5E, dark: 0x7FB69B), glowAStrength: 0.2,
        glowB: Color(light: 0x9A7A34, dark: 0xCDAD63), glowBStrength: 0.26)

    static let chambers = LokiTheme(
        id: "chambers", name: "Chambers", blurb: "Green leather, walnut and gold. A judge's library at night.",
        fresh: false, scheme: .dark,
        background: Color(hex: 0x14211B), surface: Color(hex: 0x1C2C24),
        ink: Color(hex: 0xEFE6CF), muted: Color(hex: 0xA9B3A2, high: 0xD6DDCF), line: Color(hex: 0x34463B, high: 0x5E7466),
        accent: Color(hex: 0xD6B66E), accentInk: Color(hex: 0x14211B), brass: Color(hex: 0xD6B66E),
        ok: Color(hex: 0x9DCB9F), warn: Color(hex: 0xE3B05C), green: Color(hex: 0x7FB69B),
        glowA: Color(hex: 0xD6B66E), glowAStrength: 0.14, glowB: Color(hex: 0x7FB69B), glowBStrength: 0.12)

    static let nightInk = LokiTheme(
        id: "nightInk", name: "Night Ink", blurb: "Near black, ivory type and brass. Easy on the eyes late.",
        fresh: false, scheme: .dark,
        background: Color(hex: 0x0E0F12), surface: Color(hex: 0x17191E),
        ink: Color(hex: 0xECE6D8), muted: Color(hex: 0x9A968D, high: 0xCFCAC0), line: Color(hex: 0x2A2C31, high: 0x55585F),
        accent: Color(hex: 0x9FB7D6), accentInk: Color(hex: 0x0E0F12), brass: Color(hex: 0xCDAD63),
        ok: Color(hex: 0x9DBD86), warn: Color(hex: 0xD8AD5B), green: Color(hex: 0x7FB69B),
        glowA: Color(hex: 0x7FB69B), glowAStrength: 0.08, glowB: Color(hex: 0xCDAD63), glowBStrength: 0.08)

    static let oxford = LokiTheme(
        id: "oxford", name: "Oxford", blurb: "Oxblood leather, cream pages and gold leaf. An old library in warm light.",
        fresh: false, scheme: .dark,
        background: Color(hex: 0x2C0F13), surface: Color(hex: 0x3A161B),
        ink: Color(hex: 0xF3E8D2), muted: Color(hex: 0xC9AE9A, high: 0xE6D4C4), line: Color(hex: 0x5A2A2F, high: 0x86525A),
        accent: Color(hex: 0xE2C27E), accentInk: Color(hex: 0x2C0F13), brass: Color(hex: 0xE2C27E),
        ok: Color(hex: 0xA8CFA0), warn: Color(hex: 0xF0B860), green: Color(hex: 0x9CC5A6),
        glowA: Color(hex: 0xE2C27E), glowAStrength: 0.16, glowB: Color(hex: 0x9CC5A6), glowBStrength: 0.08)

    // MARK: Fresh

    static let aurora = LokiTheme(
        id: "aurora", name: "Aurora", blurb: "Dark glass over soft violet and teal light. Rounded type.",
        fresh: true, scheme: .dark,
        background: Color(hex: 0x0B0B14), surface: Color(hex: 0x16162A),
        ink: Color(hex: 0xF4F2FF), muted: Color(hex: 0xA9A6C8, high: 0xD4D2EA), line: Color(hex: 0x2A2A40, high: 0x55557A),
        accent: Color(hex: 0x8FE3D0), accentInk: Color(hex: 0x0B0B14), brass: Color(hex: 0xC9A7FF),
        ok: Color(hex: 0x8FE3B0), warn: Color(hex: 0xFFC46B), green: Color(hex: 0x8FE3D0),
        glowA: Color(hex: 0x6B4CFF), glowAStrength: 0.45, glowB: Color(hex: 0x18C7A8), glowBStrength: 0.3)

    static let mist = LokiTheme(
        id: "mist", name: "Mist", blurb: "Soft morning color behind frosted white glass. Light and calm.",
        fresh: true, scheme: .light,
        background: Color(hex: 0xEEF0F7), surface: Color(hex: 0xFFFFFF),
        ink: Color(hex: 0x1E2233), muted: Color(hex: 0x5A5F76, high: 0x353A4F), line: Color(hex: 0xD6D9E6, high: 0x9CA1B8),
        accent: Color(hex: 0x4F4FC8), accentInk: Color(hex: 0xFFFFFF), brass: Color(hex: 0xB04878),
        ok: Color(hex: 0x2E8C6A), warn: Color(hex: 0xA86A12), green: Color(hex: 0x2E9C85),
        glowA: Color(hex: 0xB9B6FF), glowAStrength: 0.6, glowB: Color(hex: 0xA8E6D5), glowBStrength: 0.6)

    static let dusk = LokiTheme(
        id: "dusk", name: "Dusk", blurb: "A warm sunset under dark glass. Amber and rose light, crisp white type.",
        fresh: true, scheme: .dark,
        background: Color(hex: 0x1A1222), surface: Color(hex: 0x251A2E),
        ink: Color(hex: 0xFFF5EC), muted: Color(hex: 0xC8B2B9, high: 0xE8DADF), line: Color(hex: 0x3E2D45, high: 0x6C5574),
        accent: Color(hex: 0xFFB86B), accentInk: Color(hex: 0x1A1222), brass: Color(hex: 0xFF8FA3),
        ok: Color(hex: 0x8FE3B0), warn: Color(hex: 0xFFC46B), green: Color(hex: 0x8FE3B0),
        glowA: Color(hex: 0xFF7A59), glowAStrength: 0.4, glowB: Color(hex: 0xC04FA0), glowBStrength: 0.3)

    static let classic = [parchment, chambers, nightInk, oxford]
    static let freshOnes = [aurora, mist, dusk]
    static let all = classic + freshOnes
}

/// The chosen theme. Saved on this iPhone.
@Observable
final class ThemeStore: @unchecked Sendable {
    static let shared = ThemeStore()
    private static let key = "loki.theme"

    var theme: LokiTheme {
        didSet { UserDefaults.standard.set(theme.id, forKey: Self.key) }
    }

    private init() {
        let saved = UserDefaults.standard.string(forKey: Self.key)
        theme = LokiTheme.all.first { $0.id == saved } ?? .parchment
    }
}

/// Settings, Display: pick a theme. The app changes as soon as you tap one.
struct ThemePicker: View {
    private var store: ThemeStore { ThemeStore.shared }
    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionLabel(text: "Theme")
            group("Classic", LokiTheme.classic)
            group("Fresh", LokiTheme.freshOnes)
            Text(store.theme.blurb)
                .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func group(_ title: String, _ themes: [LokiTheme]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(LokiFont.uiBold(11, relativeTo: .caption2)).tracking(1.2)
                .foregroundStyle(Color.lokiMuted)
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(themes) { t in swatch(t) }
            }
        }
    }

    private func swatch(_ t: LokiTheme) -> some View {
        let chosen = store.theme.id == t.id
        return Button {
            withAnimation(.smooth(duration: 0.35)) { store.theme = t }
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous).fill(t.background)
                    RadialGradient(colors: [t.glowA.opacity(min(1, t.glowAStrength * 2.2)), .clear],
                                   center: .topLeading, startRadius: 4, endRadius: 120)
                    RadialGradient(colors: [t.glowB.opacity(min(1, t.glowBStrength * 2.2)), .clear],
                                   center: .bottomTrailing, startRadius: 4, endRadius: 110)
                    VStack(spacing: 3) {
                        Text("LOKI")
                            .font(LokiFont.display(24, fresh: t.fresh))
                            .tracking(t.fresh ? 3 : 5)
                            .foregroundStyle(t.ink)
                        Capsule().fill(t.green).frame(width: 34, height: t.fresh ? 2.5 : 1.5)
                        HStack(spacing: 5) {
                            Circle().fill(t.accent).frame(width: 8, height: 8)
                            Circle().fill(t.brass).frame(width: 8, height: 8)
                            Circle().fill(t.green).frame(width: 8, height: 8)
                        }
                        .padding(.top, 4)
                    }
                }
                .frame(height: 96)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(chosen ? Color.lokiAccent : Color.lokiLine, lineWidth: chosen ? 2.5 : 1)
                )
                HStack(spacing: 4) {
                    if chosen { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.lokiAccent) }
                    Text(t.name).font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiInk)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(t.name) theme")
        .accessibilityHint(t.blurb)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}
