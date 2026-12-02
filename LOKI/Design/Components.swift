import SwiftUI
import UIKit

/// "LOKI" in Caslon, letter-spaced, with the tagline beneath.
struct Masthead: View {
    var compact = false

    var body: some View {
        VStack(spacing: 4) {
            Text("LOKI")
                .font(LokiFont.display(compact ? 34 : 52))
                .tracking(compact ? 6 : 10)
                .foregroundStyle(Color.lokiInk)
            if !compact {
                Text("Lawyering, Opinions, Knowledge, Insight")
                    .font(LokiFont.serifItalic(15, relativeTo: .subheadline))
                    .foregroundStyle(Color.lokiMuted)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Small capital section label, like the prototype's "THE BEST CASE AGAINST".
struct SectionLabel: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(LokiFont.uiBold(12, relativeTo: .caption))
            .tracking(1.4)
            .foregroundStyle(Color.lokiMuted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A parchment card with a hairline border.
struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.lokiSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.lokiLine, lineWidth: 1))
    }
}

/// Text field styled for LOKI. 17-point text, so iOS never zooms.
struct LokiField: View {
    let label: String
    @Binding var text: String
    var prompt: String = ""
    var axis: Axis = .horizontal
    var focus: FocusState<Bool>.Binding? = nil
    /// How many lines a multi-line box shows. Applied to the box only, never the label.
    var lines: ClosedRange<Int>? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(LokiFont.uiBold(14))
                .foregroundStyle(Color.lokiInk)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
            if let focus {
                field.focused(focus)
            } else {
                field
            }
        }
    }

    private var field: some View {
        TextField(label, text: $text, prompt: Text(prompt).foregroundStyle(Color.lokiMuted), axis: axis)
            .lineLimit(lines ?? 1...1)
            .font(LokiFont.serif(17))
            .foregroundStyle(Color.lokiInk)
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .frame(minHeight: 44)
            .background(Color.lokiBackground.opacity(0.6), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Color.lokiLine, lineWidth: 1))
    }
}

/// Short error line in brass, not alarm red: we correct, we don't scold.
struct ErrorLine: View {
    let text: String?
    var body: some View {
        if let text {
            Label(text, systemImage: "exclamationmark.circle")
                .font(LokiFont.ui(14))
                .foregroundStyle(Color.lokiWarn)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel("Problem: \(text)")
        }
    }
}

/// The round seal used instead of profile photos. With a seed (a person's id or handle),
/// its rings and notches form a pattern unique to them, so two people with the same
/// initial still look different.
struct Seal: View {
    let initial: String
    var size: CGFloat = 36
    var seed: String? = nil

    private var bits: [UInt8] {
        guard let seed else { return [] }
        var h: UInt64 = 1469598103934665603
        for b in seed.utf8 { h = (h ^ UInt64(b)) &* 1099511628211 }
        return (0..<8).map { UInt8((h >> ($0 * 8)) & 0xFF) }
    }

    private static let palette: [Color] = [.lokiAccent, .lokiBrass, .lokiOK, .lokiWarn, .lokiInk]

    var body: some View {
        let b = bits
        ZStack {
            Circle().fill(Color.lokiSurface)
            if b.isEmpty {
                Circle().stroke(Color.lokiBrass, lineWidth: 1.5)
                Circle().stroke(Color.lokiBrass.opacity(0.5), lineWidth: 0.75).padding(3)
            } else {
                let notches = 3 + Int(b[0] % 6)                 // 3 to 8 notches around the rim
                let ring = Self.palette[Int(b[1]) % Self.palette.count]
                let accent = Self.palette[(Int(b[2]) + 1) % Self.palette.count]
                let turn = Double(b[3]) / 255 * 360
                Circle().stroke(ring, lineWidth: max(1.5, size * 0.05))
                ForEach(0..<notches, id: \.self) { k in
                    Capsule()
                        .fill(accent)
                        .frame(width: max(1.5, size * 0.05), height: size * (b[4] % 2 == 0 ? 0.12 : 0.18))
                        .offset(y: -size * 0.40)
                        .rotationEffect(.degrees(turn + Double(k) * 360 / Double(notches)))
                }
                Circle().stroke(accent.opacity(0.45), lineWidth: 0.75).padding(size * (b[5] % 2 == 0 ? 0.16 : 0.2))
            }
            Text(initial.isEmpty ? "?" : initial)
                .font(LokiFont.display(size * 0.44))
                .foregroundStyle(Color.lokiInk)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// The small reminder at the bottom of every page.
struct PersuasionNote: View {
    var body: some View {
        Text("Arguments on LOKI are meant to persuade. They aren't legal advice, and they may not fit your facts.")
            .font(LokiFont.ui(11, relativeTo: .caption2))
            .foregroundStyle(Color.lokiMuted)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 4)
    }
}

/// Primary action: filled Federal blue glass.
struct PrimaryButton: View {
    let title: String
    var busy = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Text(title).opacity(busy ? 0 : 1)
                if busy { ProgressView().tint(Color.lokiAccentInk) }
            }
            .font(LokiFont.uiBold(17, relativeTo: .body))
            .frame(maxWidth: .infinity, minHeight: 34)
        }
        .buttonStyle(.glassProminent)
        .tint(Color.lokiAccent)
        .disabled(busy)
        .accessibilityLabel(busy ? "\(title), working" : title)
    }
}

/// Footer note on pages written with AI help.
struct AIFootnote: View {
    var body: some View {
        Text("✦ Written with help from Claude, an AI, and reviewed by a human.")
            .font(LokiFont.ui(12, relativeTo: .caption))
            .foregroundStyle(Color.lokiMuted)
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
    }
}

// MARK: Keyboard

extension View {
    /// Adds a "Done" button above the keyboard that puts it away.
    /// Apply once per screen, inside a NavigationStack.
    func keyboardDoneButton() -> some View {
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { hideKeyboard() }
                    .font(LokiFont.uiBold(16, relativeTo: .body))
            }
        }
    }
}

@MainActor
func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}

// MARK: Home

private struct GoHomeKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    /// Returns to the Library from anywhere in the app.
    var goHome: () -> Void {
        get { self[GoHomeKey.self] }
        set { self[GoHomeKey.self] = newValue }
    }
}

// Lets a UUID drive `.sheet(item:)`.
extension UUID: @retroactive Identifiable {
    public var id: UUID { self }
}

// MARK: Back to top

/// A floating glass button that appears after scrolling down and returns to the top.
/// Apple's glass follows the system's Reduce Transparency setting automatically.
struct BackToTop: ViewModifier {
    @State private var position = ScrollPosition(edge: .top)
    @State private var show = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .onScrollGeometryChange(for: Bool.self) { geo in
                geo.contentOffset.y > 600
            } action: { _, scrolled in
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) { show = scrolled }
            }
            .overlay(alignment: A11y.isLeftHanded ? .bottomLeading : .bottomTrailing) {
                if show {
                    Button {
                        withAnimation(reduceMotion ? nil : .smooth) { position.scrollTo(edge: .top) }
                    } label: {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Color.lokiInk)
                            .frame(width: 48, height: 48)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 20)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
                    .accessibilityLabel("Back to top")
                }
            }
    }
}

extension View {
    func backToTop() -> some View { modifier(BackToTop()) }
}
