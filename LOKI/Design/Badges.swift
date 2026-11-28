import SwiftUI

/// A small label. When `interactive`, tapping it shows what it means.
struct Badge: View {
    let label: String
    var symbol: String? = nil
    var tint: Color = .lokiMuted
    var interactive = true

    @State private var showTip = false

    var body: some View {
        if interactive, let tip = Badge.tips[label] {
            Button { showTip.toggle() } label: { chip }
                .buttonStyle(.plain)
                .popover(isPresented: $showTip, arrowEdge: .bottom) {
                    Text(tip)
                        .font(LokiFont.ui(15))
                        .foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(width: 260, alignment: .leading)
                        .padding(14)
                        .presentationCompactAdaptation(.popover)
                }
                .accessibilityLabel(label)
                .accessibilityHint(tip)
        } else {
            chip.accessibilityLabel(label)
        }
    }

    private var chip: some View {
        HStack(spacing: 4) {
            if let symbol { Text(symbol) }
            Text(label)
        }
        .font(LokiFont.uiBold(12, relativeTo: .caption))
        .foregroundStyle(tint)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .overlay(Capsule().stroke(tint.opacity(0.55), lineWidth: 1))
        .contentShape(Capsule())
    }

    /// Same definitions as the prototype.
    static let tips: [String: String] = [
        "Written without AI": "The author says no AI helped write this. It's their own statement; LOKI can't verify it.",
        "AI-assisted": "Written with help from AI, such as Theodore, ChatGPT or Claude. Welcome here, and judged like everything else.",
        "Community verified": "At least 5 readers voted and 70% or more found it sound. An opinion, not a legal guarantee.",
        "Author attests": "The author says they reviewed the argument and checked every citation themselves.",
        "Proposed legislation": "A bill written by a member. LOKI only allows bills that address a single subject.",
        "Most refined": "Arguments the community has edited, debated and rated sound the most.",
        "Anonymous": "The author chose not to show their name. Moderators can still see who posted.",
        "Hidden": "Readers flagged this. It's hidden until a moderator checks it against the guidelines.",
        "Author's pick": "The author marked this as the strongest case against their own argument.",
        "Author": "Written by the author of the post.",
        "Edits accepted": "Changes other members proposed that the author accepted.",
        "AI-written": "Written by AI to explain the argument in plain English. It may miss nuance.",
        "Work in progress": "The author is still working on this and welcomes feedback. Expect it to change."
    ]
}

/// The row of badges for a post.
struct BadgeRow: View {
    let post: Post
    var interactive = true

    var body: some View {
        WrapLayout(spacing: 6) {
            if post.inProgress {
                Badge(label: "Work in progress", symbol: "◐", tint: .lokiWarn, interactive: interactive)
            }
            if post.kind == .bill {
                Badge(label: "Proposed legislation", symbol: "§", tint: .lokiAccent, interactive: interactive)
            }
            if post.aiAssisted {
                Badge(label: "AI-assisted", symbol: "✦", tint: .lokiBrass, interactive: interactive)
            } else {
                Badge(label: "Written without AI", symbol: "✍", tint: .lokiMuted, interactive: interactive)
            }
            if post.communityVerified {
                Badge(label: "Community verified", symbol: "✓", tint: .lokiOK, interactive: interactive)
            }
            if post.authorAttests {
                Badge(label: "Author attests", tint: .lokiMuted, interactive: interactive)
            }
            if post.acceptedEditCount > 0 {
                Badge(label: "Edits accepted", symbol: "\(post.acceptedEditCount)", tint: .lokiOK, interactive: interactive)
            }
            if post.hidden {
                Badge(label: "Hidden", symbol: "◌", tint: .lokiWarn, interactive: interactive)
            }
        }
    }
}
