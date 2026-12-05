import SwiftUI
import UIKit
import CoreText

/// LOKI's palette: parchment, iron-gall ink, Federal blue, brass and a touch of green. Same tokens as the prototype.
extension Color {
    static let lokiBackground = Color(light: 0xF2EBDC, dark: 0x1B1915)
    static let lokiSurface    = Color(light: 0xFAF6EC, dark: 0x232019)
    static let lokiInk        = Color(light: 0x2A251F, dark: 0xEBE2CD)
    static let lokiMuted      = Color(light: 0x6C6150, dark: 0xA59A83, highLight: 0x3E372D, highDark: 0xD9CFB9)
    static let lokiLine       = Color(light: 0xDCD0B8, dark: 0x3A352B, highLight: 0x9A8C70, highDark: 0x706652)
    static let lokiAccent     = Color(light: 0x2C4A6E, dark: 0x93B1D5)
    static let lokiAccentInk  = Color(light: 0xFAF6EC, dark: 0x1B1915)
    static let lokiBrass      = Color(light: 0x9A7A34, dark: 0xCDAD63)
    static let lokiOK         = Color(light: 0x4B6A3A, dark: 0x9DBD86)
    static let lokiWarn       = Color(light: 0x8F6313, dark: 0xD8AD5B)
    /// LOKI's green, used sparingly: a faint glow behind the page and the rule under the masthead.
    static let lokiGreen      = Color(light: 0x3E7A5E, dark: 0x7FB69B)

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

    /// The masthead.
    static func display(_ size: CGFloat, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
        .custom("LibreCaslonDisplay-Regular", size: size, relativeTo: style)
    }
    /// Reading text and headings.
    static func serif(_ size: CGFloat = 17, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(A11y.isReadable ? "AtkinsonHyperlegible-Regular" : "LibreCaslonText-Regular", size: size, relativeTo: style)
    }
    static func serifBold(_ size: CGFloat = 17, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(A11y.isReadable ? "AtkinsonHyperlegible-Bold" : "LibreCaslonText-SemiBold", size: size, relativeTo: style)
    }
    /// Formerly italic. The italic font file rendered badly on iPhone, so this uses the
    /// upright face; callers set it apart with color or a rule instead.
    static func serifItalic(_ size: CGFloat = 17, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(A11y.isReadable ? "AtkinsonHyperlegible-Regular" : "LibreCaslonText-Regular", size: size, relativeTo: style)
    }
    /// Labels, buttons and small print.
    static func ui(_ size: CGFloat = 15, relativeTo style: Font.TextStyle = .subheadline) -> Font {
        .custom(A11y.isReadable ? "AtkinsonHyperlegible-Regular" : "LibreFranklin-Regular", size: size, relativeTo: style)
    }
    static func uiBold(_ size: CGFloat = 15, relativeTo style: Font.TextStyle = .subheadline) -> Font {
        .custom(A11y.isReadable ? "AtkinsonHyperlegible-Bold" : "LibreFranklin-SemiBold", size: size, relativeTo: style)
    }
}
