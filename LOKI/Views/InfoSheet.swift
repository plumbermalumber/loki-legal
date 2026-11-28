import SwiftUI

/// Plain-language pages. Each statement must match what this build actually does.
struct InfoSheet: View {
    enum Page { case privacy, about }
    let page: Page
    @Environment(\.dismiss) private var dismiss

    private struct Block {
        let heading: String
        let lines: [String]
    }

    private var title: String { page == .privacy ? "Privacy & AI" : "About LOKI" }

    private var blocks: [Block] {
        switch page {
        case .privacy:
            return [
                Block(heading: "The short version", lines: [
                    "We don't sell your data or share it for advertising. Ever.",
                    "We collect only what LOKI needs to work.",
                    "Anything AI touches is labeled."
                ]),
                Block(heading: "What we store", lines: [
                    "Your email, to sign you in. Never shown to anyone.",
                    "Your pen name, role, bio and interests, which anyone can see.",
                    "Your AI screening choice and any scheduled deletion date, which only you can see.",
                    "In later milestones: what you post, vote on and comment on."
                ]),
                Block(heading: "What we don't", lines: [
                    "No passwords, photos, phone number, contacts or location.",
                    "No ad trackers or third-party analytics in the app."
                ]),
                Block(heading: "AI in LOKI", lines: [
                    "Theodore, the writing helper, will run on your iPhone with Apple's on-device model. Your drafts stay on your phone.",
                    "Zelda checks citations by looking them up in CourtListener's public court records. Only the citation text is sent.",
                    "AI screening runs on your iPhone, looks only at conduct, keeps nothing, and you can turn it off in your profile.",
                    "Posts written with AI help carry an AI-assisted label. Posts written without it can say so."
                ]),
                Block(heading: "Leaving", lines: [
                    "Delete your account now, or schedule it for 30 days out, from your profile. Scheduled deletions run on our server even if you never open the app again."
                ]),
                Block(heading: "Where data lives", lines: [
                    "On Supabase servers in the United States, protected by rules that let each person change only their own records."
                ])
            ]
        case .about:
            return [
                Block(heading: "What LOKI is", lines: [
                    "A library of lawful legal arguments and single-subject bills that people write, test and refine together, toward a fairer, more restorative justice system.",
                    "Disagree without dividing: we moderate conduct, never opinions."
                ]),
                Block(heading: "The name", lines: [
                    "LOKI stands for Lawyering, Opinions, Knowledge, Insight. It's also the founder's dog. Theodore and Zelda, the helpers, are the cats."
                ]),
                Block(heading: "This build", lines: [
                    "Alpha 1, for testing only. Milestone 1: sign-in, profiles and account deletion.",
                    "Nothing in LOKI is legal advice. A vote of \"sound\" means the community found it persuasive, not that a court will."
                ])
            ]
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    ForEach(blocks, id: \.heading) { block in
                        VStack(alignment: .leading, spacing: 10) {
                            SectionLabel(text: block.heading)
                            ForEach(block.lines, id: \.self) { line in
                                Text(line)
                                    .font(LokiFont.serif(17))
                                    .foregroundStyle(Color.lokiInk)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    AIFootnote().padding(.top, 8)
                }
                .padding(20)
            }
            .background(Color.lokiBackground.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .tint(Color.lokiAccent)
    }
}
