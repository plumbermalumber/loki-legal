import SwiftUI

/// Accessibility choices, saved on this iPhone. They add to (never fight) the iPhone's own settings.
enum A11y {
    static let textSize = "a11y.textSize"         // 0 = follow iPhone, 1 = large, 2 = larger, 3 = largest
    static let readable = "a11y.readable"         // Atkinson Hyperlegible instead of Caslon/Franklin
    static let contrast = "a11y.contrast"         // darker secondary text and lines
    static let reduceMotion = "a11y.reduceMotion" // no animations
    static let largerButtons = "a11y.largerButtons"
    static let leftHanded = "a11y.leftHanded"     // floating buttons on the left

    static var isReadable: Bool { UserDefaults.standard.bool(forKey: readable) }
    static var isHighContrast: Bool { UserDefaults.standard.bool(forKey: contrast) }
    static var isLeftHanded: Bool { UserDefaults.standard.bool(forKey: leftHanded) }
}

/// Applies the choices to everything below it. Used once, at the root.
struct AccessibilityRoot: ViewModifier {
    @AppStorage(A11y.textSize) private var textSize = 0
    @AppStorage(A11y.readable) private var readable = false
    @AppStorage(A11y.contrast) private var contrast = false
    @AppStorage(A11y.reduceMotion) private var reduceMotion = false
    @AppStorage(A11y.largerButtons) private var largerButtons = false
    @AppStorage(A11y.leftHanded) private var leftHanded = false

    func body(content: Content) -> some View {
        content
            .dynamicTypeSize(range)
            .controlSize(largerButtons ? .large : .regular)
            .transaction { if reduceMotion { $0.disablesAnimations = true } }
            // Fonts and colors read these settings when drawn; redraw when they change.
            .id("\(readable)-\(contrast)-\(leftHanded)")
            // Some themes are always dark or always light.
            .preferredColorScheme(ThemeStore.shared.theme.scheme)
    }

    private var range: ClosedRange<DynamicTypeSize> {
        switch textSize {
        case 1: .xLarge ... .accessibility5
        case 2: .xxLarge ... .accessibility5
        case 3: .xxxLarge ... .accessibility5
        default: .xSmall ... .accessibility5
        }
    }
}

struct AccessibilitySettings: View {
    @AppStorage(A11y.textSize) private var textSize = 0
    @AppStorage(A11y.readable) private var readable = false
    @AppStorage(A11y.contrast) private var contrast = false
    @AppStorage(A11y.reduceMotion) private var reduceMotion = false
    @AppStorage(A11y.largerButtons) private var largerButtons = false
    @AppStorage(A11y.leftHanded) private var leftHanded = false

    var body: some View {
        Card {
            SectionLabel(text: "Text size")
            Picker("Text size", selection: $textSize) {
                Text("iPhone").tag(0)
                Text("A").tag(1)
                Text("A+").tag(2)
                Text("A++").tag(3)
            }
            .pickerStyle(.segmented)
            Text(textSize == 0 ? "Follows your iPhone's text size." : "At least this size, even if your iPhone is set smaller.")
                .font(LokiFont.ui(12, relativeTo: .caption))
                .foregroundStyle(Color.lokiMuted)
        }
        Card {
            row("Readable font", "Atkinson Hyperlegible, designed for low vision, instead of LOKI's book fonts.", $readable)
            Divider().overlay(Color.lokiLine)
            row("Higher contrast", "Darker secondary text and lines.", $contrast)
            Divider().overlay(Color.lokiLine)
            row("Reduce motion", "No sliding or fading. Your iPhone's Reduce Motion setting works too.", $reduceMotion)
            Divider().overlay(Color.lokiLine)
            row("Larger buttons", "Bigger tap targets throughout.", $largerButtons)
            Divider().overlay(Color.lokiLine)
            row("Left-handed", "Puts floating buttons, like Back to top, on the left.", $leftHanded)
        }
        Text("VoiceOver, Bold Text, Reduce Transparency and Increase Contrast in your iPhone's settings all work in LOKI as well.")
            .font(LokiFont.ui(12, relativeTo: .caption))
            .foregroundStyle(Color.lokiMuted)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func row(_ title: String, _ detail: String, _ value: Binding<Bool>) -> some View {
        Toggle(isOn: value) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(LokiFont.ui(16, relativeTo: .body)).foregroundStyle(Color.lokiInk)
                Text(detail).font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
