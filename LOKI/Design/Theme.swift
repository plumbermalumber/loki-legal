import SwiftUI
import UIKit
import CoreText

/// LOKI's palette. Each token comes from the chosen theme (Settings, Display, Theme).
/// Views redraw on their own when the theme changes, because ThemeStore is observed.
extension Color {
    static var lokiBackground: Color { ThemeStore.shared.theme.background }
    static var lokiSurface: Color { ThemeStore.shared.theme.surface }
    static var lokiInk: Color { ThemeStore.shared.theme.ink }
    static var lokiMuted: Color { ThemeStore.shared.theme.muted }
    static var lokiLine: Color { ThemeStore.shared.theme.line }
    static var lokiAccent: Color { ThemeStore.shared.theme.accent }
    static var lokiAccentInk: Color { ThemeStore.shared.theme.accentInk }
    static var lokiBrass: Color { ThemeStore.shared.theme.brass }
    static var lokiOK: Color { ThemeStore.shared.theme.ok }
    static var lokiWarn: Color { ThemeStore.shared.theme.warn }
    /// LOKI's green, used sparingly: a faint glow behind the page and the rule under the masthead.
    static var lokiGreen: Color { ThemeStore.shared.theme.green }
    /// Text that reads on top of lokiGreen: near-black on a light green, near-white on a deep one.
    static var lokiOnGreen: Color {
        Color(uiColor: UIColor { traits in
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            UIColor(ThemeStore.shared.theme.green).resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a)
            let light = 0.2126 * r + 0.7152 * g + 0.0722 * b > 0.5
            return light ? UIColor(white: 0.07, alpha: 1) : UIColor(white: 0.98, alpha: 1)
        })
    }

    /// One fixed color, for themes that are always dark or always light.
    init(hex: UInt32) { self.init(uiColor: UIColor(hex: hex)) }

    /// A fixed color with a stronger version for the Higher contrast setting (or Increase Contrast).
    init(hex: UInt32, high: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: A11y.isHighContrast || traits.accessibilityContrast == .high ? high : hex)
        })
    }

    /// A color with stronger versions for the Higher contrast setting (or iPhone's Increase Contrast).
    init(light: UInt32, dark: UInt32, highLight: UInt32, highDark: UInt32) {
        self.init(uiColor: UIColor { traits in
            let high = A11y.isHighContrast || traits.accessibilityContrast == .high
            if traits.userInterfaceStyle == .dark { return UIColor(hex: high ? highDark : dark) }
            return UIColor(hex: high ? highLight : light)
        })
    }

    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}

/// Bundled, open-license fonts. Every style scales with the iPhone's text size setting.
enum LokiFont {
    static func registerAll() {
        let urls = Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? []
        for url in urls {
            _ = CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    /// Fresh themes, and the Readable font setting, use rounded Atkinson Hyperlegible throughout.
    static var rounded: Bool { A11y.isReadable || ThemeStore.shared.theme.fresh }

    /// The masthead.
    static func display(_ size: CGFloat, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
        display(size, relativeTo: style, fresh: ThemeStore.shared.theme.fresh)
    }
    static func display(_ size: CGFloat, relativeTo style: Font.TextStyle = .largeTitle, fresh: Bool) -> Font {
        .custom(fresh ? "AtkinsonHyperlegible-Bold" : "LibreCaslonDisplay-Regular", size: size, relativeTo: style)
    }
    /// Reading text and headings.
    static func serif(_ size: CGFloat = 17, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(rounded ? "AtkinsonHyperlegible-Regular" : "LibreCaslonText-Regular", size: size, relativeTo: style)
    }
    static func serifBold(_ size: CGFloat = 17, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(rounded ? "AtkinsonHyperlegible-Bold" : "LibreCaslonText-SemiBold", size: size, relativeTo: style)
    }
    /// Formerly italic. The italic font file rendered badly on iPhone, so this uses the
    /// upright face; callers set it apart with color or a rule instead.
    static func serifItalic(_ size: CGFloat = 17, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(rounded ? "AtkinsonHyperlegible-Regular" : "LibreCaslonText-Regular", size: size, relativeTo: style)
    }
    /// Labels, buttons and small print.
    static func ui(_ size: CGFloat = 15, relativeTo style: Font.TextStyle = .subheadline) -> Font {
        .custom(rounded ? "AtkinsonHyperlegible-Regular" : "LibreFranklin-Regular", size: size, relativeTo: style)
    }
    static func uiBold(_ size: CGFloat = 15, relativeTo style: Font.TextStyle = .subheadline) -> Font {
        .custom(rounded ? "AtkinsonHyperlegible-Bold" : "LibreFranklin-SemiBold", size: size, relativeTo: style)
    }
}
