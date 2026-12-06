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
                    VStack(alignment: .leading, spacing: 10) {
                        Text(tip)
                            .font(LokiFont.ui(15))
                            .foregroundStyle(Color.lokiInk)
                            .fixedSize(horizontal: false, vertical: true)
                        Button("See all labels") {
                            showTip = false
                            Router.shared.showLabels = true
                        }
                        .font(LokiFont.uiBold(14))
                    }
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

    static func tierTip(_ first: String) -> String {
        first + " Tiers: Verified at 10 votes, Bronze at 25, Silver at 50, Gold at 100, Platinum at 250, always with at least 70% Sound. Only votes from accounts at least a week old, one per iPhone, count. An opinion, not a legal guarantee."
    }

    /// Same definitions as the prototype.
    static let tips: [String: String] = [
        "Written without AI": "The author says no AI helped write this. It's their own statement; LOKI can't verify it.",
        "AI proofread": "The author wrote this without AI, then accepted spelling, grammar or punctuation fixes from Theodore, one at a time. The ideas and wording are theirs.",
        "AI-assisted": "Written with help from AI, such as Theodore, ChatGPT or Claude. Welcome here, and judged like everything else.",
        "Community verified": Badge.tierTip("At least 10 readers voted, and 70% or more found it sound."),
        "Bronze verified": Badge.tierTip("At least 25 readers voted, and 70% or more found it sound."),
        "Silver verified": Badge.tierTip("At least 50 readers voted, and 70% or more found it sound."),
        "Gold verified": Badge.tierTip("At least 100 readers voted, and 70% or more found it sound."),
        "Platinum verified": Badge.tierTip("At least 250 readers voted, and 70% or more found it sound."),
        "Used in court": "Members report this was argued in a real case, with a link to the public record. Results are self-reported; check the record.",
        "Unpublished": "Only you can see this. Its votes and markups are saved for when you republish.",
        "Author attests": "The author says they reviewed the argument and checked every citation themselves.",
        "Proposed legislation": "A bill written by a member. LOKI only allows bills that address a single subject.",
        "Most refined": "Arguments the community has edited, debated and rated sound the most.",
        "Anonymous": "The author chose not to show their name. Moderators can still see who posted.",
        "Hidden": "Readers flagged this. It's hidden until a moderator checks it against the guidelines.",
        "Edits accepted": "Changes other members suggested that the author used.",
        "Uses AI": "Theodore, LOKI's AI helper, writes this part when you ask. He reads only what's listed, usually on this iPhone, and what he writes is labeled AI-written. You decide what to make of it.",
        "AI-written": "Written entirely by AI, not a person. It may be wrong or miss nuance. You decide what to make of it.",
        "AI search help": "Apple's on-device model, on your iPhone, suggested related words for your search, and LOKI also shows posts that use them. Your exact matches always come first. It may be wrong. Your search never leaves this iPhone. Turn it off in the search bar's filter menu or in Settings, Display.",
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
            } else if post.aiProofread {
                Badge(label: "AI proofread", symbol: "✦", tint: .lokiBrass, interactive: interactive)
            } else {
                Badge(label: "Written without AI", symbol: "✍", tint: .lokiMuted, interactive: interactive)
            }
            if let tier = post.tier {
                Badge(label: tier.label, symbol: Self.symbol(tier), tint: Self.tint(tier), interactive: interactive)
            }
            if post.courtUseCount > 0 {
                Badge(label: "Used in court", symbol: "⚖", tint: .lokiAccent, interactive: interactive)
            }
            if post.unpublished {
                Badge(label: "Unpublished", symbol: "◌", tint: .lokiMuted, interactive: interactive)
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

    static func symbol(_ tier: Post.Tier) -> String {
        switch tier {
        case .verified: "✓"
        default: "●"
        }
    }

    static func tint(_ tier: Post.Tier) -> Color {
        switch tier {
        case .verified: .lokiOK
        case .bronze: Color(light: 0x8C5A2B, dark: 0xD39A64)
        case .silver: Color(light: 0x6E737A, dark: 0xBFC5CC)
        case .gold: .lokiBrass
        case .platinum: Color(light: 0x4F6D7A, dark: 0xA8C6D2)
        }
    }
}
