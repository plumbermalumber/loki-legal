import Foundation
import Observation
import FoundationModels

/// Theodore: LOKI's writing helper. Runs entirely on the iPhone, with Apple's built-in model or
/// LOKI's larger private model, so drafts never leave the phone and there's no cost or usage limit.
enum Theodore {
    enum Availability: Equatable {
        case ready, unsupported, turnedOff, downloading

        var message: String {
            switch self {
            case .ready: ""
            case .unsupported: "Theodore needs Apple Intelligence (iPhone 15 Pro or newer), or LOKI's private model from Settings, Theodore's brain."
            case .turnedOff: "Turn on Apple Intelligence in the iPhone's Settings, or download LOKI's private model from Settings, Theodore's brain."
            case .downloading: "Apple Intelligence is still getting ready on this iPhone. Try again in a little while."
            }
        }
    }

    static var availability: Availability {
        switch SystemLanguageModel.default.availability {
        case .available:
            return .ready
        case .unavailable(let reason):
            switch reason {
            case .deviceNotEligible: return .unsupported
            case .appleIntelligenceNotEnabled: return .turnedOff
            case .modelNotReady: return .downloading
            default: return .unsupported
            }
        }
    }

    /// Ready when LOKI's private model is downloaded and on, or Apple's built-in model is available.
    static var isReady: Bool { PrivateBrain.isOn || PrivateBrain.cloudOn || availability == .ready }

    /// Apple's built-in model has a small memory, so long drafts are trimmed before sending.
    /// LOKI's private model can hold more.
    static var inputLimit: Int { PrivateBrain.isOn ? 12000 : (PrivateBrain.cloudOn ? 24000 : 4000) }

    static let writingInstructions = """
    You are Theodore, the writing helper in LOKI, an app where people write lawful legal \
    arguments and single-subject bills and refine them together, toward a fairer, more \
    restorative justice system.

    How you work:
    - Be clear, concrete and brief. Plain English over legalese.
    - Structure arguments: lead with the thesis, then the reasons, then the strongest objection and an answer.
    - Never invent case names, quotations, statutes or citations. Where a source is needed, write [citation needed].
    - You are not a lawyer and this is not legal advice. Say so briefly if someone asks for advice about their own case.
    - Never include anyone's private or confidential information.
    - A bill must address one subject only. If a bill covers more than one subject, say so and suggest how to narrow it.
    - Argue in good faith. Describing why a law should change is welcome; instructions for breaking the law are not.
    """

    /// How Theodore lays out a bill, so LOKI can export it with numbered lines like a real one.
    static func billShape(_ draft: PostDraft) -> String {
        let act = draft.level == "Local" ? "ordinance" : "Act"
        return """
        Write it as a bill, in plain text with no markdown, asterisks or pound signs. \
        Put each section heading on its own line in capitals, like: SECTION 1. SHORT TITLE. \
        then SEC. 2. FINDINGS. then SEC. 3. DEFINITIONS. (only if needed), then the operative \
        sections, and last SEC. N. EFFECTIVE DATE. Put each section's text on the lines after its heading. \
        Use (a), (b) for subsections and (1), (2) for paragraphs, each starting its own line. \
        In SECTION 1 write: This \(act) may be cited as the "<short title>". \
        Don't write the enacting clause ("Be it enacted..."); LOKI adds it. One subject only.
        """
    }

    /// Turns errors into short, plain sentences.
    static func friendly(_ error: Error) -> String {
        let text = String(describing: error)
        if text.contains("exceededContextWindowSize") {
            return "That was too long for Theodore to hold at once. Try a shorter request, or start a new chat."
        }
        if text.contains("guardrailViolation") {
            return "Theodore can't help with that one. Try rephrasing it."
        }
        if text.contains("unsupportedLanguageOrLocale") {
            return "Theodore only works in English for now."
        }
        if text.contains("rateLimited") || text.contains("concurrentRequests") {
            return "Theodore is busy. Try again in a moment."
        }
        if text.contains("decodingFailure") {
            return "Theodore lost his place partway through. Try again, or ask for something shorter."
        }
        if text.contains("quotaLimitReached") {
            return "You've used today's Private Cloud Compute limit. Theodore will use Apple's on-device model until it resets, or switch in Settings, Theodore's brain."
        }
        if text.contains("assetsUnavailable") {
            return "Apple Intelligence is still getting ready on this iPhone. Try again in a little while."
        }
        return "Theodore couldn't finish that. Try again."
    }

    /// Runs model work away from the main thread, so the screen never freezes while Theodore
    /// thinks, and marks when LOKI's private model is mid-answer (see PrivateBrain.recoverIfNeeded).
    static func offMain<T>(_ work: @Sendable @escaping () async throws -> T) async throws -> T {
        let usingPrivate = PrivateBrain.isOn
        if usingPrivate { PrivateBrain.markRunning(true) }
        defer { if usingPrivate { PrivateBrain.markRunning(false) } }
        let result = try await Task.detached(priority: .userInitiated) { Box(try await work()) }.value
        if usingPrivate { PrivateBrain.loaded = true }
        return result.value
    }

    /// Lets any result cross back from the background task.
    struct Box<T>: @unchecked Sendable { let value: T; init(_ v: T) { value = v } }

    // MARK: Questions from the Apple Watch

    struct NotReady: Error {}

    /// A short answer that fits a watch screen. Runs on this iPhone.
    static func watchAnswer(_ question: String, history: String) async throws -> String {
        guard isReady else { throw NotReady() }
        let session = Theodore.session(writingInstructions + """

        Your answers are read on an Apple Watch: under 70 words, plain sentences, no lists or headings.
        """)
        let prompt = (history.isEmpty ? "" : "Conversation so far:\n\(String(history.suffix(2500)))\n\n") + "Question: \(question)"
        return try await offMain { try await session.respond(to: prompt, options: GenerationOptions(temperature: 0.7, maximumResponseTokens: 160)).content }
    }

    // MARK: Challenge me (Theodore writes one, just for fun)

    /// A practice argument or bill for the member to argue against. Never posted.
    static func practicePiece(category: String, bill: Bool) async throws -> TheodoreDraft {
        let session = Theodore.session(writingInstructions)
        let what = bill ? "a single-subject model bill" : "a legal argument"
        let shape = bill ? "Write the text in sections (SECTION 1. SHORT TITLE., SEC. 2. ...)." : "Thesis first, then reasons, the strongest objection, and an answer to it."
        let prompt = """
        Write \(what) about \(category) for a member to practice arguing against. Take a clear, \
        debatable position that thoughtful people disagree about. \(shape) Use [citation needed] \
        instead of inventing sources. Keep the text under 350 words.
        """
        let options = GenerationOptions(temperature: 0.9, maximumResponseTokens: 900)
        return try await offMain { try await Theodore.structured(session, prompt, TheodoreDraft.self, options) }
    }

    /// Friendly feedback on the member's answer to a practice piece.
    static func judgeRebuttal(title: String, text: String, rebuttal: String) async throws -> String {
        let session = Theodore.session(writingInstructions)
        let prompt = """
        A member is practicing: they argued against the piece below. In under 150 words, say what \
        their answer does well, the one thing that would make it stronger, and whether it lands. \
        Be encouraging and honest.

        Piece: \(title)
        \(String(text.prefix(inputLimit / 2)))

        Their answer:
        \(String(rebuttal.prefix(inputLimit / 2)))
        """
        return try await offMain { try await session.respond(to: prompt, options: GenerationOptions(temperature: 0.6, maximumResponseTokens: 320)).content }
    }

    // MARK: Proofread

    /// Spelling, grammar and punctuation fixes only. The author accepts or skips each one.
    static func proofread(_ text: String) async throws -> [ProofFix] {
        let session = Theodore.session("""
        You are a careful proofreader for legal writing. Fix only clear mistakes in spelling, grammar \
        and punctuation. Never change meaning, tone, word choice, legal terms, names, quotations or \
        citations. Never rewrite sentences for style. If there are no mistakes, return no fixes.
        """)
        let prompt = """
        Proofread this. For each mistake, copy the exact words that are wrong (a few words, exactly as \
        written), give the corrected words, and a reason of a few words. At most 12 fixes.

        \(String(text.prefix(inputLimit)))
        """
        let options = GenerationOptions(sampling: .greedy, maximumResponseTokens: 700)
        let result = try await offMain { try await Theodore.structured(session, prompt, Proofread.self, options) }
        var seen = Set<String>()
        return result.fixes.filter { f in
            !f.original.isEmpty && f.original != f.fixed && text.contains(f.original) && seen.insert(f.original).inserted
        }
    }

    // MARK: Case briefs (from the real opinion text Zelda fetched)

    static let caseInstructions = """
    You are Theodore, LOKI's writing helper, studying a court opinion with a member. Use ONLY the \
    opinion text you're given. Never add facts, quotes, holdings or cases that aren't in it. If the \
    text doesn't answer something, say the excerpt doesn't say. Plain English, short paragraphs. \
    This is study help, not legal advice.
    """

    /// The part of the opinion that fits Theodore's memory, and how much of it that is.
    static func excerpt(_ o: Zelda.Opinion, room: Int) -> (text: String, share: Int) {
        let full = (o.syllabus.isEmpty ? "" : "[SYLLABUS]\n\(o.syllabus)\n\n") + o.text
        let cut = String(full.prefix(room))
        let share = full.isEmpty ? 100 : min(100, Int((Double(cut.count) / Double(full.count) * 100).rounded()))
        return (cut, o.truncated ? min(share, 99) : share)
    }

    /// The paragraphs that matter most for one part of the brief (in their original order),
    /// so a long opinion's test or dissent isn't missed just because it comes late.
    static func focused(_ o: Zelda.Opinion, room: Int, words: [String]) -> String {
        let full = (o.syllabus.isEmpty ? "" : "[SYLLABUS]\n\(o.syllabus)\n\n") + o.text
        guard full.count > room else { return full }
        let paras = full.components(separatedBy: "\n").filter { $0.count > 40 }
        let scored = paras.enumerated().map { (i, p) -> (Int, Int) in
            let l = p.lowercased()
            return (i, words.reduce(0) { $0 + l.components(separatedBy: $1).count - 1 })
        }
        var keep = Set<Int>()
        var used = 0
        for (i, score) in scored.sorted(by: { $0.1 > $1.1 }) where score > 0 {
            guard used + paras[i].count <= room else { continue }
            keep.insert(i)
            used += paras[i].count
        }
        // Fill any room left with the opening, which usually holds the facts and posture.
        for i in paras.indices where !keep.contains(i) {
            guard used + paras[i].count <= room else { break }
            keep.insert(i)
            used += paras[i].count
        }
        return keep.sorted().map { paras[$0] }.joined(separator: "\n")
    }

    /// A full case brief, written in three readings so each part gets Theodore's full attention:
    /// the brief itself, the test the court used, and the separate opinions.
    static func briefCase(_ o: Zelda.Opinion) async throws -> String {
        let year = String(o.dateFiled.prefix(4))
        let options = GenerationOptions(temperature: 0.2, maximumResponseTokens: 900)

        let core = Theodore.session(caseInstructions)
        let corePrompt = """
        Write a case brief of \(o.caseName) (\(year)). Use these headings exactly, each on its own line \
        in bold like **Facts**, then the section:
        **Court and posture**: which court, how the case got here, and what the lower courts did.
        **Facts**: the facts that mattered to the decision (3 to 6 sentences).
        **Question presented**: the legal question, as a yes-or-no question.
        **Holding**: the answer and the outcome (affirmed, reversed, remanded).
        **Reasoning**: the court's main steps, as 3 to 6 short bullet points starting with "- ".
        **Rule**: the rule of law this case stands for, in one or two sentences.
        If the text doesn't say something, write "The opinion text doesn't say." Use only this text:

        \(excerpt(o, room: inputLimit).text)
        """
        let brief = try await offMain { try await core.respond(to: corePrompt, options: options).content }

        let testSession = Theodore.session(caseInstructions)
        let testPrompt = """
        From this opinion in \(o.caseName), explain the legal test or standard the court used, if any. \
        Start with the bold heading **Test used**, then:
        - Name: what the test or standard is called (for example strict scrutiny, the Strickland test, \
        reasonable expectation of privacy), and the case it comes from if the opinion says.
        - Elements: each prong, factor or element, numbered.
        - Applied: for each one, how the court applied it to these facts and what it found.
        - Result: how the test decided the case.
        If the court used no named test, say so and describe the standard it did apply. Use only this text:

        \(focused(o, room: inputLimit, words: ["test", "prong", "factor", "element", "standard", "scrutiny", "whether", "must show", "requires", "balanc"]))
        """
        let test = try await offMain { try await testSession.respond(to: testPrompt, options: options).content }

        let otherSession = Theodore.session(caseInstructions)
        let otherPrompt = """
        From this opinion in \(o.caseName), write two short sections with bold headings:
        **Separate opinions**: any concurrence or dissent, who wrote it if the text says, and its main point. \
        If the text has none, say the excerpt shows none.
        **Why it matters**: what this case changed or settled, and when someone might cite it (2 to 3 sentences).
        Use only this text:

        \(focused(o, room: inputLimit, words: ["dissent", "concur", "we hold", "today", "overrule", "precedent", "this court has"]))
        """
        let other = try await offMain { try await otherSession.respond(to: otherPrompt, options: options).content }

        return [brief, test, other].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.joined(separator: "\n\n")
    }

    /// Theodore's main study tool: the court's test, taken apart. What it is, where it comes from,
    /// how hard it is to pass, why courts use it, then each element: what it asks, why it's there,
    /// and how this court applied it. Two readings, so each half gets his full attention.
    static let testInstructions = """
    You are Theodore, LOKI's study helper. You explain how a court reasoned, for law students and \
    for people with no legal training. Plain English, short paragraphs, define any legal term the \
    first time you use it. What this court did and found must come ONLY from the opinion text you're \
    given: never invent facts, quotes, holdings or cases. You may add widely known general background \
    about a test (what it is, why it exists), but mark each such sentence "(general background, not \
    from this opinion)". If you're unsure, say so. This is study help, not legal advice.
    """

    static func breakDownTest(_ o: Zelda.Opinion) async throws -> String {
        let year = String(o.dateFiled.prefix(4))
        let options = GenerationOptions(temperature: 0.2, maximumResponseTokens: 900)
        let testWords = ["test", "prong", "factor", "element", "standard", "scrutiny", "whether", "must show",
                         "requires", "balanc", "burden", "compelling", "narrowly", "tailored", "rational basis",
                         "intermediate", "legitimate", "substantial", "we apply", "we hold"]

        let first = Theodore.session(testInstructions)
        let firstPrompt = """
        Explain the legal test the court used in \(o.caseName) (\(year)). Use these headings exactly, \
        each on its own line in bold like **The test**, then the section:
        **The test**: its name, and in one sentence the question it asks. If the court used no named \
        test, say so and name the standard it did apply.
        **Where it comes from**: the case, constitutional text or statute the opinion ties it to.
        **How hard it is to pass**: who carries the burden, and how demanding the test is. Compare it \
        to the levels courts use (for example strict scrutiny needs a compelling interest and a narrowly \
        tailored law, so most laws fail it; rational basis needs only a legitimate interest, so most pass).
        **Why courts use it**: what this test protects, and why courts chose it over a looser or \
        stricter one.
        The opinion text:

        \(focused(o, room: inputLimit, words: testWords))
        """
        let overview = try await offMain { try await first.respond(to: firstPrompt, options: options).content }

        let second = Theodore.session(testInstructions)
        let secondPrompt = """
        You already explained the test in \(o.caseName) (\(year)) like this:
        \(String(overview.prefix(700)))

        Now take it apart. Use these headings exactly, in bold:
        **Step by step**: number each element, prong or factor. For each one, four short lines:
        - What it asks
        - Why it's there
        - How the court applied it here
        - What the court found
        "How the court applied it" and "What the court found" must come only from the opinion text below.
        **Result**: how the test decided the case.
        **Where people go wrong**: one or two common misunderstandings of this test.
        **In plain words**: the whole test and outcome in two sentences.
        The opinion text:

        \(focused(o, room: max(2000, inputLimit - 900), words: testWords))
        """
        let steps = try await offMain { try await second.respond(to: secondPrompt, options: options).content }

        return [overview, steps].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.joined(separator: "\n\n")
    }

    static func askAboutCase(_ o: Zelda.Opinion, question: String, history: String) async throws -> String {
        let session = Theodore.session(caseInstructions)
        let part = excerpt(o, room: max(1500, inputLimit - history.count - question.count))
        let prompt = """
        Opinion: \(o.caseName) (\(o.dateFiled.prefix(4)))
        \(part.text)

        \(history.isEmpty ? "" : "Conversation so far:\n\(history)\n\n")Question: \(question)
        Answer in under 150 words, using only the opinion text.
        """
        return try await offMain { try await session.respond(to: prompt, options: GenerationOptions(temperature: 0.3, maximumResponseTokens: 400)).content }
    }

    // MARK: Explain it simply

    static func explainSimply(title: String, thesis: String, body: String) async throws -> String {
        let session = Theodore.session("""
        You explain legal arguments and bills to people with no legal training. Use plain, everyday \
        words, short sentences, and no jargon. Don't add facts or citations that aren't in the text. \
        Don't take sides.
        """)
        let prompt = """
        Explain this in 3 to 5 short sentences a 14-year-old could follow: what it claims, and why.

        Title: \(title)
        Thesis: \(thesis)
        Text: \(String(body.prefix(inputLimit)))
        """
        return try await offMain { try await session.respond(to: prompt, options: GenerationOptions(temperature: 0.3, maximumResponseTokens: 220)).content }
    }

    /// Checks should give the same answer for the same text: no randomness, short output.
    static let checkOptions = GenerationOptions(sampling: .greedy, maximumResponseTokens: 120)

    // MARK: Conduct screening

    struct ScreenNote: Equatable {
        let rule: String
        let fix: String
    }

    /// Checks text against the guidelines' Not allowed list only, never opinions.
    /// Returns nil when it looks fine, or when the check can't run. Nothing is saved.
    static func screen(_ text: String) async -> ScreenNote? {
        guard isReady else { return nil }
        let rules = FlagReason.all.map { "- \($0.name): \($0.detail)" }.joined(separator: "\n")
        let session = Theodore.session("""
        You check posts in a legal debate community for conduct problems only. These are the only rules:
        \(rules)

        These are always fine and must never be flagged: unpopular or provocative opinions; sharp \
        criticism of laws, courts, judges, police, officials or institutions; arguing that a law should \
        change or be struck down; describing crimes, cases or court records factually; strong language \
        aimed at ideas rather than people. When unsure, it's fine.
        """)
        let prompt = """
        Does this text clearly break one of the rules? Text:
        <<<
        \(String(text.prefix(inputLimit)))
        >>>
        """
        do {
            let result = try await offMain { try await Theodore.structured(session, prompt, ScreenResult.self, checkOptions) }
            guard result.breaksRule,
                  let match = FlagReason.all.first(where: { $0.name.lowercased() == result.rule.lowercased() })
            else { return nil }
            let fix = result.fix.trimmingCharacters(in: .whitespacesAndNewlines)
            return ScreenNote(rule: match.name, fix: fix.isEmpty ? match.detail : fix)
        } catch {
            return nil
        }
    }
}

extension Theodore {
    /// The open standard for private markups: blunt language and swearing are fine;
    /// only the extremes are stopped. Required for markups (no opt-out), advisory nowhere.
    static let markupRules: [(name: String, detail: String)] = [
        ("Threats", "Threatening or encouraging violence against anyone."),
        ("Slurs and hate", "Slurs or attacks on people for who they are, such as race, religion, sex, sexuality, disability or national origin."),
        ("Sexual harassment", "Sexual comments or advances aimed at a person."),
        ("Personal information", "Someone's private details, such as a home address, phone number or medical information."),
        ("Confidential client information", "Anything covered by attorney-client privilege or a duty of confidentiality.")
    ]

    /// Returns a note when a markup crosses one of the lines above, nil when it's fine.
    /// If the check can't run on this iPhone, it returns nil (the author can still block).
    static func screenMarkup(_ text: String) async -> ScreenNote? {
        guard isReady else { return nil }
        let rules = markupRules.map { "- \($0.name): \($0.detail)" }.joined(separator: "\n")
        let session = Theodore.session("""
        You check private notes that members send to the author of a legal argument. The standard is \
        deliberately open. These are always fine and must never be flagged: swearing and profanity \
        (including "fuck"), bluntness, sarcasm, harsh criticism of the argument or its reasoning, \
        criticism of laws, courts, judges, police or officials, and describing crimes or cases. \
        Flag only clear examples of these rules:
        \(rules)
        When unsure, it's fine.
        """)
        do {
            let prompt = "Does this note clearly break one of the rules?\n<<<\n\(String(text.prefix(inputLimit)))\n>>>"
            let result = try await offMain { try await Theodore.structured(session, prompt, ScreenResult.self, checkOptions) }
            guard result.breaksRule,
                  let match = markupRules.first(where: { $0.name.lowercased() == result.rule.lowercased() }) else { return nil }
            let fix = result.fix.trimmingCharacters(in: .whitespacesAndNewlines)
            return ScreenNote(rule: match.name, fix: fix.isEmpty ? match.detail : fix)
        } catch {
            return nil
        }
    }
}

// MARK: Structured output

@Generable
struct TheodoreDraft {
    @Guide(description: "A clear, specific title, under 120 characters")
    var title: String
    @Guide(description: "The core claim in one or two sentences. For a bill, what it does, in one sentence.")
    var thesis: String
    @Guide(description: "The full text. An argument in plain paragraphs; a bill in sections, each heading on its own line")
    var body: String
}

@Generable
struct ProofFix {
    @Guide(description: "The exact words that are wrong, copied exactly from the text, a few words long")
    var original: String
    @Guide(description: "The same words, corrected")
    var fixed: String
    @Guide(description: "Why, in a few words, such as 'spelling' or 'missing comma'")
    var reason: String
}

@Generable
struct Proofread {
    @Guide(description: "Each spelling, grammar or punctuation mistake; empty if there are none")
    var fixes: [ProofFix]
}

@Generable
struct ScreenResult {
    @Guide(description: "true only if the text clearly breaks one of the listed rules")
    var breaksRule: Bool
    @Guide(description: "The name of the rule broken, exactly as listed, or an empty string")
    var rule: String
    @Guide(description: "One short, friendly sentence on how to fix it, or an empty string")
    var fix: String
}

@Generable
struct Weakness {
    @Guide(description: "The weak point in one sentence, naming the specific claim it's about")
    var point: String
    @Guide(description: "Why a judge, legislator or opposing lawyer would attack it, in one or two sentences")
    var why: String
    @Guide(description: "A concrete way to fix or shore it up, in one or two sentences")
    var fix: String
}

@Generable
struct StressTest {
    @Guide(description: "The three to five most serious weaknesses, most serious first")
    var weaknesses: [Weakness]
}

@Generable
struct Counterargument {
    @Guide(description: "The strongest objection, stated the way its best advocate would")
    var objection: String
    @Guide(description: "What makes that objection persuasive")
    var strength: String
    @Guide(description: "How the author should answer it")
    var answer: String
}

@Generable
struct SubjectCheck {
    @Guide(description: "true only if the bill addresses a single subject")
    var singleSubject: Bool
    @Guide(description: "Each distinct subject the bill touches, a few words each")
    var subjects: [String]
    @Guide(description: "One or two sentences of advice")
    var advice: String
}

@Generable
struct FormFill {
    @Guide(description: "argument or bill")
    var kind: String
    @Guide(description: "A clear, specific title, under 120 characters")
    var title: String
    @Guide(description: "The closest category, copied exactly from the list in the request")
    var category: String
    @Guide(description: "Where the law comes from: Federal, State, Local, Tribal, Multiple, or Not sure")
    var level: String
    @Guide(description: "For State or Local laws, the state's full name; otherwise empty")
    var state: String
    @Guide(description: "For Local laws, the city or county; otherwise empty")
    var city: String
    @Guide(description: "Statute, Regulation, Ordinance, Constitutional provision, Court precedent or doctrine, Agency policy or practice, Court rule, Other, or Not sure")
    var lawType: String
    @Guide(description: "The law's name or citation only if the member gave it; otherwise empty. Never invent one.")
    var lawName: String
    @Guide(description: "The thesis in one or two sentences; for a bill, what it does in one sentence")
    var thesis: String
    @Guide(description: "The full text, under 500 words, with [citation needed] where a source belongs")
    var body: String
}

// MARK: Writing together

/// A conversation with Theodore while writing. Saved on this iPhone so nothing is lost,
/// and cleared when the draft is published or cleared.
@MainActor
@Observable
final class TheodoreChat {
    struct Message: Identifiable, Equatable, Codable {
        var id = UUID()
        let fromTheodore: Bool
        let text: String
    }

    static let welcome = """
    Hi, I'm Theodore. Tell me what you want to argue, or what your bill should do: the law involved, \
    where it applies, and anything you already know. When you're ready, tap Fill out my form and I'll \
    put it all into your draft (title, category, jurisdiction, thesis and text) for you to review. \
    Everything stays on this iPhone.
    """

    var messages: [Message] = [] { didSet { save() } }
    var busy = false
    var error: String?
    /// True when there's conversation that hasn't been put into the form yet.
    var unfilled = false { didSet { save() } }

    @ObservationIgnored private let storageKey: String
    @ObservationIgnored private var warm: LanguageModelSession?

    init(storageKey: String) {
        self.storageKey = storageKey
        if let saved = Vault.load(Saved.self, storageKey) {
            messages = saved.messages
            unfilled = saved.unfilled
        }
    }

    var hasTalked: Bool { messages.contains { !$0.fromTheodore } }

    private struct Saved: Codable { let messages: [Message]; let unfilled: Bool }

    private func save() {
        let saved = Saved(messages: Array(messages.suffix(60)), unfilled: unfilled)
        Vault.save(saved, storageKey)
    }

    nonisolated static func clearStored(_ key: String) { Vault.remove(key) }

    func reset() {
        messages = []
        error = nil
        unfilled = false
    }

    /// Loads the model ahead of time so the first answer comes faster.
    func prewarm() {
        guard Theodore.isReady, warm == nil, !PrivateBrain.isOn else { return }
        let s = Theodore.session(Theodore.writingInstructions)
        s.prewarm()
        warm = s
    }

    /// Each task gets a fresh session, so earlier answers don't get repeated back.
    private func freshSession() -> LanguageModelSession {
        defer { warm = nil }
        return warm ?? Theodore.session(Theodore.writingInstructions)
    }

    /// Context Theodore needs about the draft so far.
    nonisolated static func describe(_ d: PostDraft) -> String {
        let kind = d.kind == .bill ? "a single-subject bill" : "a legal argument"
        var lines = ["The member is writing \(kind)."]
        if !d.title.isEmpty { lines.append("Title: \(d.title)") }
        if !d.category.isEmpty { lines.append("Category: \(d.category)") }
        if !d.level.isEmpty { lines.append("Jurisdiction: \([d.level, d.place].filter { !$0.isEmpty }.joined(separator: ", "))") }
        if !d.lawName.isEmpty { lines.append("\(d.kind == .bill ? "Law it amends" : "Law challenged"): \(d.lawName)") }
        if !d.thesis.isEmpty { lines.append("\(d.kind == .bill ? "What it does" : "Thesis"): \(d.thesis)") }
        if !d.body.isEmpty { lines.append("Text so far:\n\(String(d.body.prefix(Theodore.inputLimit)))") }
        return lines.joined(separator: "\n")
    }

    private func recentTalk(_ count: Int = 6) -> String {
        messages.suffix(count)
            .map { ($0.fromTheodore ? "Theodore: " : "Member: ") + String($0.text.prefix(700)) }
            .joined(separator: "\n")
    }

    private func say(_ text: String) { messages.append(Message(fromTheodore: true, text: text)) }

    /// Runs one task with a retry: if the first try fails (other than a refusal), it tries
    /// again with less context.
    private func attempt<T>(_ user: String?, _ work: @Sendable @escaping (LanguageModelSession, Bool) async throws -> T) async -> T? {
        guard !busy else { return nil }
        if let user { messages.append(Message(fromTheodore: false, text: user)) }
        busy = true
        error = nil
        defer { busy = false }
        do {
            let session = freshSession()
            return try await Theodore.offMain { try await work(session, false) }
        } catch {
            if String(describing: error).contains("guardrailViolation") {
                self.error = Theodore.friendly(error)
                return nil
            }
            do {
                // If Private Cloud Compute failed (offline, or today's limit), retry on this iPhone.
                let session = Theodore.session(Theodore.writingInstructions, onDevice: PrivateBrain.cloudOn)
                return try await Theodore.offMain { try await work(session, true) }
            } catch {
                self.error = Theodore.friendly(error)
                return nil
            }
        }
    }

    nonisolated private static let chatOptions = GenerationOptions(temperature: 0.8, maximumResponseTokens: 450)
    nonisolated private static let writeOptions = GenerationOptions(temperature: 0.6, maximumResponseTokens: 1100)

    // MARK: Conversation

    func ask(_ request: String, about draft: PostDraft) async {
        let trimmed = request.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let history = recentTalk()
        let reply = await attempt(trimmed) { session, short in
            let prompt = """
            \(Self.describe(draft))

            \(short ? "" : "Conversation so far:\n\(history)\n")
            The member now says: \(trimmed)

            Reply to exactly what they just said, specific to their words. Don't repeat earlier answers. \
            If they're describing an argument or bill, ask about anything missing (the law involved, where it \
            applies, the main reasons) in one short question.
            """
            return try await session.respond(to: prompt, options: Self.chatOptions).content
        }
        if let reply {
            say(reply)
            unfilled = true
        }
    }

    func stressTest(_ draft: PostDraft) async {
        let talk = recentTalk(4)
        if draft.thesis.isEmpty && draft.body.isEmpty && !hasTalked {
            messages.append(Message(fromTheodore: false, text: "Stress-test it."))
            say("There's nothing to test yet. Tell me what you want to argue, or write a thesis, and I'll find its weak spots.")
            return
        }
        guard let result = await attempt("Stress-test it.", { session, _ in
            try await Theodore.structured(session, """
                \(Self.describe(draft))

                Stress-test this as a skeptical judge, legislator and opposing lawyer would. Find the most \
                serious weaknesses in its reasoning, evidence, legal basis and wording. Be specific to this text, \
                not generic. If there's little text yet, test the thesis and the conversation so far:
                \(talk)
                """, StressTest.self, Self.writeOptions)
        }) else { return }
        let lines = result.weaknesses.prefix(5).enumerated().map { i, w in
            "\(i + 1). \(w.point)\nWhy it's vulnerable: \(w.why)\nFix: \(w.fix)"
        }
        say(lines.isEmpty ? "I couldn't find clear weaknesses. Add more text and try again." : "Here's where it's weakest:\n\n" + lines.joined(separator: "\n\n"))
    }

    func counterargument(_ draft: PostDraft) async {
        guard let c = await attempt("What's the strongest counterargument?", { session, _ in
            try await Theodore.structured(session, """
                \(Self.describe(draft))

                Give the single strongest counterargument, stated as its best advocate would, then how the \
                author should answer it. Be specific to this text.
                """, Counterargument.self, Self.writeOptions)
        }) else { return }
        say("The strongest case against:\n\(c.objection)\n\nWhy it lands: \(c.strength)\n\nHow to answer it: \(c.answer)")
    }

    func checkSubject(_ draft: PostDraft) async {
        guard let c = await attempt("Is it one subject?", { session, _ in
            try await Theodore.structured(session, """
                \(Self.describe(draft))

                Does this bill address only one subject? List each distinct subject it touches.
                """, SubjectCheck.self, Self.writeOptions)
        }) else { return }
        let list = c.subjects.map { "• \($0)" }.joined(separator: "\n")
        say((c.singleSubject ? "Yes, that's one subject." : "That looks like more than one subject:") + (list.isEmpty ? "" : "\n\(list)") + "\n\n\(c.advice)")
    }

    // MARK: Writing into the draft

    /// Writes or rewrites the draft's title, thesis and text.
    func write(_ request: String, from draft: PostDraft) async -> TheodoreDraft? {
        let history = recentTalk()
        let result = await attempt(request) { session, short in
            let shape = draft.kind == .bill
                ? Theodore.billShape(draft)
                : "Write it as an argument: thesis first, then reasons with [citation needed] where sources belong, the strongest objection, and an answer to it."
            return try await Theodore.structured(session, """
                \(Self.describe(draft))

                \(short ? "" : "Conversation so far:\n\(history)\n")
                Request: \(request)

                \(shape) Keep the text under \(short ? 300 : 500) words.
                """, TheodoreDraft.self, Self.writeOptions)
        }
        if result != nil {
            say("I wrote that into your draft. Read it closely and make it yours; you can undo it.")
            unfilled = false
        }
        return result
    }

    /// Turns the conversation into a filled-out form: kind, title, category, jurisdiction,
    /// law, thesis and text.
    func fillForm(from draft: PostDraft) async -> FormFill? {
        let history = recentTalk(10)
        let categories = Legal.groups.flatMap { $0.categories }.joined(separator: "; ")
        let result = await attempt(nil) { session, short in
            try await Theodore.structured(session, """
                Fill out the posting form for this member, from what they told you and their draft so far.

                Draft so far:
                \(Self.describe(draft))

                \(short ? "" : "Conversation:\n\(history)\n")
                Category must be copied exactly from this list: \(categories)
                Use "Not sure" for anything the member didn't say. Never invent a law, case or citation.
                """, FormFill.self, Self.writeOptions)
        }
        if result != nil {
            say("I filled out your form. Review every field before you publish; you can undo it.")
            unfilled = false
        }
        return result
    }
}

// MARK: Structured answers on either model

/// The JSON shape LOKI's private model is asked to reply in, for answers with set fields.
protocol PlainShape: Generable {
    static var jsonShape: String { get }
}

extension Theodore {
    struct UnreadableAnswer: Error {}

    /// Answers with set fields (like a stress test's list of weaknesses).
    /// Apple's model fills the fields directly. LOKI's private model is asked for plain JSON
    /// instead, which is read here: filling fields directly on the private model crashed LOKI.
    nonisolated static func structured<T: PlainShape>(
        _ session: LanguageModelSession, _ prompt: String, _ type: T.Type, _ options: GenerationOptions
    ) async throws -> T {
        guard PrivateBrain.active != nil else {
            return try await session.respond(to: prompt, generating: type, options: options).content
        }
        let ask = prompt + """


            Reply with only a JSON object in exactly this shape, and nothing before or after it:
            \(T.jsonShape)
            /no_think
            """
        let reply = try await session.respond(to: ask, options: options).content
        return try T(GeneratedContent(json: jsonObject(in: reply)))
    }

    /// The JSON object in a reply, skipping any thinking the model wrote first.
    nonisolated static func jsonObject(in reply: String) throws -> String {
        var text = reply
        if let end = text.range(of: "</think>") { text = String(text[end.upperBound...]) }
        guard let open = text.firstIndex(of: "{"), let close = text.lastIndex(of: "}"), open < close else {
            throw UnreadableAnswer()
        }
        return String(text[open...close])
    }
}

extension ScreenResult: PlainShape {
    static let jsonShape = #"{"breaksRule": false, "rule": "the rule's name exactly as listed, or empty", "fix": "one short sentence, or empty"}"#
}
extension StressTest: PlainShape {
    static let jsonShape = #"{"weaknesses": [{"point": "the weak point in one sentence", "why": "why it would be attacked", "fix": "how to fix it"}]} with three to five weaknesses, most serious first"#
}
extension Counterargument: PlainShape {
    static let jsonShape = #"{"objection": "the strongest objection", "strength": "why it's persuasive", "answer": "how the author should answer it"}"#
}
extension SubjectCheck: PlainShape {
    static let jsonShape = #"{"singleSubject": true, "subjects": ["a few words each"], "advice": "one or two sentences"}"#
}
extension Proofread: PlainShape {
    static let jsonShape = #"{"fixes": [{"original": "the exact wrong words", "fixed": "the corrected words", "reason": "a few words"}]} with an empty list if there are no mistakes"#
}
extension TheodoreDraft: PlainShape {
    static let jsonShape = #"{"title": "under 120 characters", "thesis": "one or two sentences", "body": "the full text in plain paragraphs, using \n\n between paragraphs"}"#
}
extension FormFill: PlainShape {
    static let jsonShape = #"{"kind": "argument or bill", "title": "", "category": "", "level": "Federal, State, Local, Tribal, Multiple, or Not sure", "state": "", "city": "", "lawType": "", "lawName": "", "thesis": "", "body": ""}"#
}
