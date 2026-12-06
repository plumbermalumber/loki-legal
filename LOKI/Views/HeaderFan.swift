import SwiftUI

/// LOKI's top buttons, tucked into one: Home. Tap it and Settings, Notifications and the
/// citation scanner fling out beside it like a stretched rubber band, overshoot, snap back and
/// wobble for a moment. Tap Home again to go home. They tuck away again after a few seconds.
/// Sits top right or top left (Settings, Display), or turn it off there to keep two buttons in
/// each corner, always showing. With VoiceOver on, every button is simply shown.
struct HeaderFan: View {
    enum Side: String, CaseIterable, Identifiable {
        case right, left, corners
        var id: String { rawValue }
        var title: String {
            switch self {
            case .right: "Tucked right"
            case .left: "Tucked left"
            case .corners: "Corners"
            }
        }
    }
    static let sideKey = "loki.headerSide"

    let side: Side
    let badge: Int
    @Binding var open: Bool
    let onHome: () -> Void
    let onSettings: () -> Void
    let onInbox: () -> Void
    let onScan: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    private struct Item: Identifiable {
        let id: String
        let symbol: String
        let label: String
        let action: () -> Void
    }

    /// In order, nearest Home first: Settings, Notifications, scanner.
    private var items: [Item] {
        [
            Item(id: "settings", symbol: "gearshape", label: "Settings", action: onSettings),
            Item(id: "inbox", symbol: badge > 0 ? "bell.badge" : "bell",
                 label: badge > 0 ? "Notifications, \(badge) new" : "Notifications", action: onInbox),
            Item(id: "scan", symbol: "text.viewfinder", label: "Cite check with Zelda", action: onScan),
        ]
    }

    /// Loose and springy: about a 50% overshoot that settles in roughly two seconds.
    private var rubberBand: Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : .interpolatingSpring(mass: 1, stiffness: 95, damping: 4.2)
    }

    private var showing: Bool { open || voiceOver }

    var body: some View {
        Button {
            if voiceOver {
                onHome()
            } else if open {
                close()
                onHome()
            } else {
                withAnimation(rubberBand) { open = true }
            }
        } label: {
            orb("house", tint: open ? .lokiGreen : .lokiInk)
                .overlay {
                    Circle().stroke(Color.lokiGreen.opacity(open ? 0.6 : 0), lineWidth: 1.2)
                }
                .overlay(alignment: .topTrailing) {
                    // New notifications show on Home while the buttons are tucked away.
                    if badge > 0 && !showing {
                        Circle().fill(Color.lokiGreen).frame(width: 10, height: 10)
                            .overlay(Circle().stroke(Color.lokiBackground, lineWidth: 1.5))
                            .offset(x: -2, y: 2)
                    }
                }
                .animation(.easeOut(duration: 0.2), value: open)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(voiceOver || open ? "Home" : "Home. More buttons")
        .accessibilityHint(voiceOver || open ? "" : "Shows Settings, Notifications and Cite check")
        // The buttons fly out beside Home, over the masthead, without moving anything else.
        .overlay(alignment: side == .left ? .leading : .trailing) {
            HStack(spacing: 8) {
                if side == .left { Color.clear.frame(width: 44 + 4, height: 1) }
                if showing {
                    let ordered = side == .left ? items : Array(items.reversed())
                    ForEach(Array(ordered.enumerated()), id: \.element.id) { index, item in
                        // The farthest button travels the farthest, so the row stretches out.
                        let step = side == .left ? index + 1 : ordered.count - index
                        let distance = CGFloat(step) * 52 * (side == .left ? -1 : 1)
                        Button {
                            close()
                            item.action()
                        } label: {
                            orb(item.symbol, tint: item.id == "inbox" && badge > 0 ? .lokiGreen : .lokiInk)
                                .overlay(alignment: .topTrailing) {
                                    if item.id == "inbox" && badge > 0 {
                                        Text("\(min(badge, 99))")
                                            .font(LokiFont.uiBold(11, relativeTo: .caption2))
                                            .foregroundStyle(Color.lokiAccentInk)
                                            .padding(.horizontal, 5)
                                            .frame(minWidth: 18, minHeight: 18)
                                            .background(Color.lokiAccent, in: Capsule())
                                            .offset(x: 4, y: -4)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(item.label)
                        .transition(.asymmetric(
                            insertion: .offset(x: distance)
                                .combined(with: .opacity)
                                .animation(rubberBand.delay(Double(step - 1) * 0.05)),
                            removal: .offset(x: distance * 0.6)
                                .combined(with: .opacity)
                                .animation(.easeIn(duration: 0.18))))
                    }
                }
                if side == .right { Color.clear.frame(width: 44 + 4, height: 1) }
            }
            .fixedSize()
        }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.7), trigger: open)
        .task(id: open) {
            guard open else { return }
            try? await Task.sleep(for: .seconds(6))
            close()
        }
    }

    private func orb(_ symbol: String, tint: Color) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(tint)
            .frame(width: 44, height: 44)
            .lokiGlass(Circle())
            .contentShape(Circle())
    }

    private func close() {
        withAnimation(.easeIn(duration: 0.18)) { open = false }
    }
}
