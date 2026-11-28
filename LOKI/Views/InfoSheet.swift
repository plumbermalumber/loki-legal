import SwiftUI

/// Plain-language pages. Each statement must match what this build actually does.
struct InfoSheet: View {
    enum Page { case privacy, about, guidelines }
    let page: Page
    @Environment(\.dismiss) private var dismiss

    private struct Block {
        let heading: String
        let lines: [String]
    }

    private var title: String {
        switch page {
        case .privacy: "Privacy & AI"
        case .about: "About LOKI"
        case .guidelines: "Community guidelines"
        }
    }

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
                    "What you post. If you post anonymously, readers never see who wrote it; only moderators can.",
                    "Your votes. Totals are public; how you voted is visible only to you.",
                    "Drafts stay on your iPhone until you publish."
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
        case .guidelines:
            return [
                Block(heading: "The short version", lines: [
                    "Argue hard about ideas. Treat people well. When someone gets it wrong, we'd rather help them make it right than push them out."
                ]),
                Block(heading: "What you're paying for", lines: [
                    "Your purchase covers the app. Posting, voting, commenting and the rest of community life are a privilege, not part of the purchase. That privilege can be paused or removed if these guidelines are broken. We're forgiving, and we aim for the widest possible free speech in a respectful community."
                ]),
                Block(heading: "Our outlook", lines: [
                    "LOKI tests ideas about the law in the open, including unpopular and uncomfortable ones. We moderate conduct, not opinions. Disagreement belongs in the Sound and Not sound votes, not in removals.",
                    "We treat each other the way we hope the justice system will: fair, proportionate, explained consequences, aimed at repair rather than punishment."
                ]),
                Block(heading: "Welcome here", lines: [
                    "Unpopular, provocative or minority positions, argued in good faith.",
                    "Sharp criticism of an argument, a law, a court or a public institution.",
                    "Pointing out mistakes, bad citations and weak reasoning, even bluntly.",
                    "Changing your mind, and saying so."
                ]),
                Block(heading: "Not allowed", lines: [
                    "Harassment. Attacking, insulting or repeatedly targeting a person instead of their argument.",
                    "Threats. Threatening or encouraging violence against anyone.",
                    "Personal information. Posting someone's private details, such as a home address, phone number or medical information.",
                    "Confidential client information. Anything covered by attorney-client privilege or a duty of confidentiality.",
                    "Impersonation. Pretending to be someone else, or claiming to be a lawyer when you aren't.",
                    "Helping someone commit a crime. Arguing that a law should change is welcome. Instructions for breaking it are not.",
                    "Spam. Advertising, self-promotion, or posts that aren't legal arguments.",
                    "Bad-faith flagging. Flagging an argument just because you disagree with it."
                ]),
                Block(heading: "How review works", lines: [
                    "The AI on your phone checks each new post and comment against the Not allowed list only, never opinions. Clear problems go back to the author with a friendly note; anything unsure goes to a person. Anyone can turn this off in their Profile and rely on community flags instead.",
                    "Anyone can flag a post, and must pick which guideline it breaks.",
                    "At 3 flags, the post is hidden until a moderator looks at it. With fewer flags, it stays up.",
                    "A moderator reviews it against these guidelines only, not against their own views.",
                    "You hear why. If action is taken, you're told which guideline and what you can do about it.",
                    "You can respond. Ask for a second look, and where possible a different moderator will review it.",
                    "Screening and flags arrive in later milestones of this alpha."
                ]),
                Block(heading: "If a guideline is broken", lines: [
                    "Most problems are honest mistakes, and most end at the first step.",
                    "A note. A private, friendly heads-up naming the guideline and how to fix it. The post may stay hidden until it's edited.",
                    "A chance to repair. Edit the post and, where someone was hurt, acknowledge it. Once it's fixed, the post comes back and the matter is closed.",
                    "A pause. For repeated problems, a short break from posting, usually a week. You can still read.",
                    "Removal. Only for serious or continued harm. Even then, you can ask to come back after six months.",
                    "Threats, doxxing and sustained harassment can go straight to a pause or removal, to protect the person targeted.",
                    "Clean slate. Notes fade after six months in good standing."
                ]),
                Block(heading: "Moderators", lines: [
                    "Moderators follow these same guidelines. When someone else is available, they don't review arguments they wrote or voted on, and they can be asked to explain any decision."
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
                    "Alpha 1, for testing only. Milestones 1 and 2: sign-in, profiles, the library, writing and voting.",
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
