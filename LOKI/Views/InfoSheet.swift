import SwiftUI

/// Plain-language pages: Privacy & AI, Community guidelines, About.
/// Every statement must match what the app actually does.
struct InfoSheet: View {
    enum Page { case privacy, about, guidelines, labels }
    let page: Page
    @Environment(\.dismiss) private var dismiss

    // MARK: Content model

    enum Style { case promises, bullets, welcome, notAllowed, numbered, paragraphs }

    struct Item {
        let lead: String?
        let text: String
    }

    struct Part {
        let heading: String
        var intro: String? = nil
        var style: Style = .bullets
        var items: [Item] = []
        var outro: String? = nil
    }

    struct Content {
        let title: String
        let subtitle: String
        let lede: String?
        let parts: [Part]
    }

    private static func i(_ lead: String, _ text: String) -> Item { Item(lead: lead, text: text) }
    private static func p(_ text: String) -> Item { Item(lead: nil, text: text) }

    private var content: Content {
        switch page {
        case .privacy: Self.privacy
        case .guidelines: Self.guidelines
        case .about: Self.about
        case .labels: Self.labels
        }
    }

    // MARK: Layout

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 30) {
                    header
                    ForEach(content.parts.indices, id: \.self) { index in
                        section(content.parts[index])
                    }
                    if page == .privacy {
                        Link(destination: Config.privacyPolicyURL) {
                            Label("Read the full privacy policy", systemImage: "arrow.up.right.square")
                                .font(LokiFont.uiBold(16))
                        }
                    }
                    AIFootnote().padding(.top, 4)
                }
                .padding(.horizontal, 22)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .backToTop()
            .lokiBackdrop()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .tint(Color.lokiAccent)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(content.title)
                .font(LokiFont.display(36, relativeTo: .largeTitle))
                .foregroundStyle(Color.lokiInk)
                .accessibilityAddTraits(.isHeader)
            Text(content.subtitle)
                .font(LokiFont.serifItalic(17))
                .foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
            Rectangle().fill(Color.lokiBrass).frame(width: 56, height: 2).padding(.top, 4)
            if let lede = content.lede {
                Text(lede)
                    .font(LokiFont.serif(21, relativeTo: .title3))
                    .foregroundStyle(Color.lokiInk)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
            }
        }
    }

    private func section(_ part: Part) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(part.heading)
                .font(LokiFont.serifBold(22, relativeTo: .title2))
                .foregroundStyle(Color.lokiInk)
                .accessibilityAddTraits(.isHeader)
            if let intro = part.intro {
                paragraph(intro)
            }
            if !part.items.isEmpty {
                items(part)
            }
            if let outro = part.outro {
                Text(outro)
                    .font(LokiFont.ui(14))
                    .foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private func items(_ part: Part) -> some View {
        switch part.style {
        case .paragraphs:
            VStack(alignment: .leading, spacing: 12) {
                ForEach(part.items.indices, id: \.self) { n in itemText(part.items[n]) }
            }
        case .promises:
            VStack(alignment: .leading, spacing: 16) {
                ForEach(part.items.indices, id: \.self) { n in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.title3)
                            .foregroundStyle(Color.lokiAccent)
                            .accessibilityHidden(true)
                        Text(part.items[n].text)
                            .font(LokiFont.serifBold(18))
                            .foregroundStyle(Color.lokiInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .lokiSurface(radius: 16, rim: Color.lokiAccent.opacity(0.6))
        default:
            VStack(alignment: .leading, spacing: 0) {
                ForEach(part.items.indices, id: \.self) { n in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        marker(part.style, number: n + 1)
                        itemText(part.items[n])
                    }
                    .padding(.vertical, 12)
                    if n < part.items.count - 1 {
                        Divider().overlay(Color.lokiLine)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .lokiSurface(radius: 16)
        }
    }

    @ViewBuilder
    private func marker(_ style: Style, number: Int) -> some View {
        switch style {
        case .welcome:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.lokiOK).accessibilityHidden(true)
        case .notAllowed:
            Image(systemName: "xmark.circle").foregroundStyle(Color.lokiWarn).accessibilityHidden(true)
        case .numbered:
            Text("\(number)")
                .font(LokiFont.display(19, relativeTo: .headline))
                .foregroundStyle(Color.lokiBrass)
                .frame(minWidth: 18)
                .accessibilityLabel("Step \(number)")
        default:
            Text("•").font(LokiFont.serifBold(18)).foregroundStyle(Color.lokiBrass).accessibilityHidden(true)
        }
    }

    private func itemText(_ item: Item) -> some View {
        Group {
            if let lead = item.lead {
                Text("\(Text(lead).font(LokiFont.serifBold(17))) \(item.text)")
            } else {
                Text(item.text)
            }
        }
        .font(LokiFont.serif(17))
        .foregroundStyle(Color.lokiInk)
        .lineSpacing(2)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func paragraph(_ text: String) -> some View {
        Text(text)
            .font(LokiFont.serif(17))
            .foregroundStyle(Color.lokiInk)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Privacy & AI

    private static let privacy = Content(
        title: "Privacy & AI",
        subtitle: "What we keep, what we don't, and where AI is involved.",
        lede: nil,
        parts: [
            Part(heading: "Our promises", style: .promises, items: [
                p("We don't sell your data or share it for advertising. Ever."),
                p("We collect only what LOKI needs to work."),
                p("Anything AI touches is labeled.")
            ]),
            Part(heading: "What we store", items: [
                i("Your email.", "Used only to send your sign-in link. LOKI never sends notification or marketing emails. Never shown to anyone."),
                i("Your profile.", "Your Loki number, role and interests. Anyone can see these."),
                i("Your settings.", "Your AI screening choice and any scheduled deletion date. Only you can see these."),
                i("What you post.", "If you post anonymously, readers never see who wrote it. Only moderators can."),
                i("Your votes.", "Totals are public. How you voted is visible only to you. To keep ratings fair, votes count after an account is a week old, and only one account per iPhone counts. For that, Apple's DeviceCheck stores a private yes-or-no mark for this iPhone. It doesn't identify you or your phone to LOKI."),
                i("Views.", "When you open someone's post, it counts once toward their total. Authors see only the number, never who."),
                i("Markups.", "Notes you leave on someone's work go only to its author, who sees a code like Reviewer D0FB instead of your name. Markups others leave on your work are visible only to you."),
                i("Drafts from AI apps.", "If you connect Claude, ChatGPT or Gemini, drafts they save for you. Only you can see them."),
                i("Notifications.", "To send them, we store a code from Apple that identifies this iPhone for push messages. It's removed when you sign out or delete your account. You choose what reaches you in LOKI and on your lock screen in Settings, Notifications."),
                i("The widget.", "The Argument of the day widget reads only the public argument of the day. It knows nothing about you."),
                i("Feedback.", "What you send through Contact, with the app version, so we can fix problems."),
                i("Connector links.", "If you connect Claude, ChatGPT or Gemini, we keep only a fingerprint of each link, plus when it was last used. Revoke a link anytime in Settings (the gear, top right)."),
                i("Flags and blocks.", "Private. Moderators see flags so they can review them. Nobody else sees who you flagged or blocked, and blocked people aren't told."),
                i("Drafts.", "Your draft, revisions and Theodore chats stay on your iPhone until you publish. Signing out erases them.")
            ]),
            Part(heading: "What we don't", style: .notAllowed, items: [
                p("No passwords, photos, phone number, contacts or location."),
                p("No ad trackers or third-party analytics in the app.")
            ]),
            Part(heading: "AI in LOKI", items: [
                i("Theodore,", "the writing helper, uses the brain you choose in Settings, Theodore's brain. Apple's on-device model (the default) and the open models you can download run only on your iPhone: your drafts and chats never leave it, and the models don't keep anything. If you choose Apple's Private Cloud Compute instead, Theodore's requests go to Apple's servers, which Apple says keep nothing and outside researchers can check. Private mode always keeps him on your iPhone."),
                i("The writing check", "(word count, reading level, plainer words, long sentences, citations in your text) uses simple rules on your iPhone. It isn't AI and sends nothing. Zelda looks up citations only when you ask."),
                i("Explain it simply", "also uses Theodore's brain. Its summaries are labeled AI-written and aren't saved."),
                i("Zelda", "isn't AI. She looks citations up in CourtListener's public court records. Only the citation text is sent, through LOKI's server, so LOKI's key stays private."),
                i("Cite check", "(the viewfinder button, top left) is Zelda too, and isn't AI. How a citation is written is checked on your iPhone. To check it's real, only the citation text goes through LOKI's server to public sources: CourtListener, Harvard's Caselaw Access Project, Justia, Cornell's Legal Information Institute, GovInfo, the House's U.S. Code site and eCFR. If you scan with the camera, the picture is read on your iPhone and never saved or sent."),
                i("Offline,", "LOKI shows the last library it loaded and your profile, saved on this iPhone so the app opens without a connection. Both are removed when you sign out."),
                i("Certificates of Authorship", "record a fingerprint (SHA-256) of each post's exact text on LOKI's server. Making one sends only that fingerprint, never your text, to FreeTSA.org, an independent timestamp service."),
                i("Trends", "counts public posts and votes on LOKI's server, with no AI, and never shows anyone's individual votes. If you ask Theodore about it, he reads only the titles and vote counts you choose, with Theodore's brain, and his answer is labeled AI-written."),
                i("Importing a file", "into Write reads your PDF or Word file on this iPhone, including scanned pages, and fills in what it can with plain rules, not AI. The file isn't uploaded. Only if you tap \"Let Theodore fill in the rest\" does AI read it, and then your post is labeled AI-assisted."),
                i("Study this case", "fetches the court's opinion from CourtListener through LOKI's server, and Theodore reads it on your iPhone to break down the court's test or write a full brief. Ask another AI opens Claude or ChatGPT with only the case name, citation and link, under that company's privacy terms."),
                i("The conduct check", "runs with Theodore's brain before you post (on your iPhone unless you chose Private Cloud Compute), looks only at the Not allowed list, and keeps nothing. It never blocks you; you decide. You can turn it off in Settings (the gear, top right)."),
                i("Labels.", "Posts written with AI help say AI-assisted. Posts written without it can say so. If the author only accepted spelling or grammar fixes from Theodore, the post says AI proofread."),
                i("Claude, ChatGPT and Gemini,", "only if you connect them. They can read the library and your own posts and ideas, and save drafts for you, under their own privacy terms. They can never post, vote, comment or message for you."),
                i("Private mode", "keeps writing entirely on your iPhone: Theodore and the checks run here, and Zelda turns off because she sends citations to CourtListener."),
                i("Theodore on Apple Watch", "answers on your iPhone. Conversations aren't saved.")
            ]),
            Part(heading: "On your iPhone", items: [
                i("Encrypted.", "Drafts, revisions, Theodore chats and ideas waiting to upload are saved in files that iOS encrypts with your passcode. They can't be read while your iPhone is locked, and they're left out of iCloud and computer backups."),
                i("Your sign-in", "is kept in the iPhone's Keychain."),
                i("Hidden in the app switcher.", "LOKI covers the screen when you leave it, so drafts aren't visible when you swipe between apps."),
                i("Downloaded models", "are checked against fingerprints built into the app before they're ever used."),
                i("Your Saved list", "stays on this iPhone, encrypted, and is erased when you sign out. What you write in Argue against it is never saved or posted."),
                i("Copied connector links", "stay on this iPhone (not shared to your other devices) and clear from the clipboard after 2 minutes.")
            ]),
            Part(heading: "Who helps run LOKI", intro: "We share only what each needs to do its job, and none of them may use it for advertising.", items: [
                i("Supabase", "hosts LOKI's database and server code in the United States, and sends your sign-in emails."),
                i("Apple", "delivers notifications, provides DeviceCheck, runs Siri requests you make, and runs Private Cloud Compute if you choose it. If you've allowed it in iPhone Settings, Apple shares crash reports with us, without your name."),
                i("CourtListener", "(Free Law Project) receives the citation text Zelda looks up, through LOKI's server, never your name."),
                i("Hugging Face", "serves the open model files if you download one. Nothing about you or your writing is sent."),
                i("Claude, ChatGPT and Gemini", "only if you connect them, under their own privacy terms.")
            ]),
            Part(heading: "Leaving", style: .paragraphs, items: [
                p("Delete your account now, or schedule it for 30 days out, from Settings. Scheduled deletions run on our server even if you never open the app again. Deleting removes your profile, posts and votes.")
            ]),
            Part(heading: "Where data lives", style: .paragraphs, items: [
                p("On Supabase servers in the United States, protected by rules that let each person change only their own records.")
            ])
        ])

    // MARK: Guidelines

    private static let guidelines = Content(
        title: "Community guidelines",
        subtitle: "How we disagree without dividing.",
        lede: "Argue hard about ideas. Treat people well. When someone gets it wrong, we'd rather help them make it right than push them out.",
        parts: [
            Part(heading: "Our outlook", style: .paragraphs, items: [
                p("LOKI tests ideas about the law in the open, including unpopular and uncomfortable ones. We moderate conduct, not opinions. Disagreement belongs in the Sound and Not sound votes, not in removals."),
                p("We treat each other the way we hope the justice system will: fair, proportionate, explained consequences, aimed at repair rather than punishment.")
            ]),
            Part(heading: "Welcome here", style: .welcome, items: [
                p("Unpopular, provocative or minority positions, argued in good faith."),
                p("Sharp criticism of an argument, a law, a court or a public institution."),
                p("Pointing out mistakes, bad citations and weak reasoning, even bluntly."),
                p("Changing your mind, and saying so.")
            ]),
            Part(heading: "Not allowed", style: .notAllowed, items: [
                i("Harassment.", "Attacking, insulting or repeatedly targeting a person instead of their argument."),
                i("Threats.", "Threatening or encouraging violence against anyone."),
                i("Personal information.", "Posting someone's private details, such as a home address, phone number or medical information."),
                i("Confidential client information.", "Anything covered by attorney-client privilege or a duty of confidentiality."),
                i("Impersonation.", "Pretending to be someone else, or claiming to be a lawyer when you aren't."),
                i("Helping someone commit a crime.", "Arguing that a law should change is welcome. Instructions for breaking it are not."),
                i("Spam.", "Advertising, self-promotion, or posts that aren't legal arguments."),
                i("Bad-faith flagging.", "Flagging an argument just because you disagree with it.")
            ]),
            Part(heading: "Borrowing ideas", style: .paragraphs, items: [
                p("Ideas here are meant to be shared, challenged and built on. You may borrow an argument and make it your own in your own words. Copying someone's post word for word is blocked."),
                p("This is a human experiment. We hope people will try and engage with this new frontier honestly and with integrity. We understand people might feel hurt because someone took something of theirs. But we ask our community to appreciate the free exchange of ideas in an attempt to make a better experience for us all.")
            ]),
            Part(heading: "Markups", items: [
                i("Private.", "Your notes go only to the author. Nobody else sees them, and you stay anonymous."),
                i("Say it straight.", "Bluntness and swearing are fine here."),
                i("Only the extremes are stopped.", "Before a markup is sent, an AI check using Theodore's brain (on your iPhone unless you chose Private Cloud Compute) stops threats, slurs, sexual harassment, someone's private details, and client confidences. Nothing else. We're still tuning that line, so tell us through Contact if it gets one wrong."),
                i("Authors are in charge.", "They can use a suggestion, resolve a note, or block a reviewer without learning who they are.")
            ]),
            Part(heading: "How review works", style: .numbered, items: [
                i("A check before posting.", "Theodore's brain (on your iPhone unless you chose Private Cloud Compute) checks each new post against the Not allowed list only, never opinions. If it spots a likely problem, you get a friendly note and decide whether to edit or post. You can turn this off in Settings (the gear, top right)."),
                i("Flags.", "Anyone can flag a post, and must pick which guideline it breaks."),
                i("Three flags.", "At 3 flags, the post is hidden until a moderator looks at it. With fewer, it stays up."),
                i("Review.", "A moderator checks it against these guidelines only, not their own views."),
                i("You hear why.", "If action is taken, you're told which guideline and what you can do about it."),
                i("You can respond.", "Ask for a second look, and where possible a different moderator will review it.")
            ]),
            Part(heading: "If a guideline is broken",
                 intro: "Most problems are honest mistakes, and most end at the first step.",
                 style: .numbered, items: [
                    i("A note.", "A private, friendly heads-up naming the guideline and how to fix it. The post may stay hidden until it's edited."),
                    i("A chance to repair.", "Edit the post and, where someone was hurt, acknowledge it. Once it's fixed, the post comes back and the matter is closed."),
                    i("A pause.", "For repeated problems, a short break from posting, usually a week. You can still read."),
                    i("Removal.", "Only for serious or continued harm. Even then, you can ask to come back after six months.")
                 ],
                 outro: "Threats, doxxing and sustained harassment can go straight to a pause or removal, to protect the person targeted. Notes fade after six months in good standing."),
            Part(heading: "What you're paying for", style: .paragraphs, items: [
                p("Your purchase covers the app. Posting, voting, marking up and the rest of community life are a privilege, not part of the purchase. That privilege can be paused or removed if these guidelines are broken. We're forgiving, and we aim for the widest possible free speech in a respectful community.")
            ]),
            Part(heading: "Moderators", style: .paragraphs, items: [
                p("Moderators follow these same guidelines. When someone else is available, they don't review arguments they wrote or voted on, and they can be asked to explain any decision.")
            ])
        ])

    // MARK: Labels

    private static let labels = Content(
        title: "What the labels mean",
        subtitle: "Every badge you'll see in LOKI, in plain words.",
        lede: nil,
        parts: [Part(heading: "Labels", items: Badge.tips.keys.sorted().map { i($0 + ".", Badge.tips[$0] ?? "") })])

    // MARK: About

    private static let about = Content(
        title: "About LOKI",
        subtitle: "Lawyering, Opinions, Knowledge, Insight.",
        lede: "A library of lawful legal arguments and single-subject bills that people write, test and refine together, toward a fairer, more restorative justice system.",
        parts: [
            Part(heading: "Our principle", style: .paragraphs, items: [
                p("Disagree without dividing. We moderate conduct, never opinions, and every vote is about whether an argument is sound, not whether you like it.")
            ]),
            Part(heading: "Built with AI, decided by people", style: .paragraphs, items: [
                p("Every line of this app was written by AI, at the direction of people. We say so because we always try to be transparent."),
                p("We need to empathize with the fact that some people distrust AI, as we all should to a degree. But we should also engage with this new tool and refine it in a way that helps us do more good than harm."),
                p("So in LOKI, AI is always labeled, optional and reversible: Theodore suggests, Zelda checks public records, and people make every decision.")
            ]),
            Part(heading: "Made together", intro: "In the spirit of being open about AI, here's who did what.", items: [
                i("The founder", "had the idea and the name, sets the direction and makes every final decision. Ideas from the founder include Theodore and Zelda, the green and gold colors, swipe pages, private markups instead of public fights, Challenge me, Surprise me, the most contested post, votes only, open change history, everyone as a numbered Loki with Certificates of Authorship, Trends, importing documents, the case brief's test breakdown, and keeping LOKI simple."),
                i("Claude, an AI by Anthropic,", "wrote every line of code and the database, suggested how to build each idea, raised risks, costs and privacy concerns, and ran the security checks."),
                i("Together.", "Most features went back and forth between us, and many changed because one of us pushed back. LOKI keeps evolving that way.")
            ]),
            Part(heading: "A human experiment", style: .paragraphs, items: [
                p("This is a human experiment. We hope people will try and engage with this new frontier honestly and with integrity. We understand people might feel hurt because someone took something of theirs. But we ask our community to appreciate the free exchange of ideas in an attempt to make a better experience for us all."),
                p("You may borrow and reword someone's argument. Copying it word for word is blocked.")
            ]),
            Part(heading: "How feedback works", style: .paragraphs, items: [
                p("Readers mark up arguments privately, sentence by sentence. Only the author sees markups, and reviewers stay anonymous. Ratings stay public, so the best work rises.")
            ]),
            Part(heading: "The name", style: .paragraphs, items: [
                p("LOKI is the founder's dog. Theodore and Zelda are the cats.")
            ]),
            Part(heading: "Who's who", style: .paragraphs, items: [
                p("Everyone on LOKI is a Loki with a number, like Loki 4821. No names and no titles, so arguments win on their merits. (Yes, a multiverse of Lokis.) Each post comes with a Certificate of Authorship that only its author holds, for when credit matters. " + Profile.roleDisclaimer)
            ]),
            Part(heading: "What the labels mean", items: Badge.tips.keys.sorted().map { i($0 + ".", Badge.tips[$0] ?? "") }),
            Part(heading: "This build", items: [
                i("Alpha 1.", "For testing only. Posts from accounts marked (Test account) are sample content to try the review system on."),
                i("Ready now:", "writing with Theodore (on Apple's on-device model, Apple's Private Cloud Compute, or a downloaded Qwen or Gemma model), private markups, ratings with verification tiers, Zelda's citation checks, Used in court, Argument of the day, Ask Theodore on Apple Watch and Siri, notifications in LOKI and on the lock screen, bill export with numbered lines, Surprise me, Challenge me (argue against a member's post, or practice on one Theodore writes), private \"Argue against it\" practice, a writing check (reading level, plainer words, citation spotting), Theodore proofreading, §, ¶ and v. keys, For you and Saved pages (swipe from Home), Most contested of the day and Most sound this week, Trends with shareable charts, Cite check (scan or type a citation; Zelda checks the form and confirms it against up to four public sources), opening offline, Certificates of Authorship, importing a PDF or Word file into Write, Theodore's test breakdown (what the court's test is, why it exists, how hard it is to pass, and how each part was applied), full case briefs, interests by area of law and topic, eleven themes (classic, fresh and futuristic), community polls and messages from LOKI in Notifications, \"Votes only\" posts, \"Shaped by the community\" change history, Face ID lock, an Argument of the day widget, Liquid Glass appearance, connectors for Claude, ChatGPT and Gemini, and accessibility settings."),
                i("Coming next:", "A shareable web page for each argument, and the App Store launch.")
            ]),
            Part(heading: "Not legal advice", style: .paragraphs, items: [
                p("Nothing in LOKI is legal advice. A \"sound\" vote means the community found an argument persuasive, not that a court will.")
            ])
        ])
}
