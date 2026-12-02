import Foundation
import Observation
import FoundationModels

/// Theodore: LOKI's writing helper. Runs entirely on the iPhone with Apple's on-device model,
/// so drafts never leave the phone and there's no cost or usage limit.
enum Theodore {
    enum Availability: Equatable {
        case ready, unsupported, turnedOff, downloading

        var message: String {
            switch self {
            case .ready: ""
            case .unsupported: "Theodore needs an iPhone with Apple Intelligence (iPhone 15 Pro or newer)."
            case .turnedOff: "Theodore uses Apple Intelligence. Turn it on in Settings, Apple Intelligence & Siri."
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
        default:
            return .unsupported
        }
    }

    static var isReady: Bool { availability == .ready }

    /// The on-device model has a small memory, so long drafts are trimmed before sending.
    static let inputLimit = 4000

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
        return "Theodore couldn't finish that. Try again."
    }

    // MARK: Questions from the Apple Watch

    struct NotReady: Error {}

    /// A short answer that fits a watch screen. Runs on this iPhone.
    static func watchAnswer(_ question: String, history: String) async throws -> String {
        guard isReady else { throw NotReady() }
        let session = LanguageModelSession(instructions: writingInstructions + """

        Your answers are read on an Apple Watch: under 70 words, plain sentences, no lists or headings.
        """)
        let prompt = (history.isEmpty ? "" : "Conversation so far:\n\(String(history.suffix(2500)))\n\n") + "Question: \(question)"
        return try await session.respond(to: prompt).content
    }

    // MARK: Explain it simply

    static func explainSimply(title: String, thesis: String, body: String) async throws -> String {
        let session = LanguageModelSession(instructions: """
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
        return try await session.respond(to: prompt).content
    }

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
        let session = LanguageModelSession(instructions: """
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
            let result = try await session.respond(to: prompt, generating: ScreenResult.self).content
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
        let session = LanguageModelSession(instructions: """
        You check private notes that members send to the author of a legal argument. The standard is \
        deliberately open. These are always fine and must never be flagged: swearing and profanity \
        (including "fuck"), bluntness, sarcasm, harsh criticism of the argument or its reasoning, \
        criticism of laws, courts, judges, police or officials, and describing crimes or cases. \
        Flag only clear examples of these rules:
        \(rules)
        When unsure, it's fine.
        """)
        do {
            let result = try await session.respond(to: "Does this note clearly break one of the rules?\n<<<\n\(String(text.prefix(inputLimit)))\n>>>",
                                                   generating: ScreenResult.self).content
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
    @Guide(description: "The core claim in one or two sentences. For a bill, the one subject it addresses, in one sentence.")
    var thesis: String
    @Guide(description: "The full text of the argument or bill, in plain paragraphs")
    var body: String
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

// MARK: Writing together

/// A conversation with Theodore while writing. Lives only in memory on this iPhone.
@MainActor
@Observable
final class TheodoreChat {
    struct Message: Identifiable, Equatable {
        let id = UUID()
        let fromTheodore: Bool
        let text: String
    }

    var messages: [Message] = []
    var busy = false
    var error: String?
    @ObservationIgnored private var session = LanguageModelSession(instructions: Theodore.writingInstructions)

    func reset() {
        messages = []
        error = nil
        session = LanguageModelSession(instructions: Theodore.writingInstructions)
    }

    /// Context Theodore needs about the draft so far.
    static func describe(_ d: PostDraft) -> String {
        let kind = d.kind == .bill ? "a single-subject bill" : "a legal argument"
        var lines = ["The member is writing \(kind)."]
        if !d.title.isEmpty { lines.append("Title: \(d.title)") }
        if !d.category.isEmpty { lines.append("Category: \(d.category)") }
        if !d.level.isEmpty { lines.append("Jurisdiction: \([d.level, d.place].filter { !$0.isEmpty }.joined(separator: ", "))") }
        if !d.lawName.isEmpty { lines.append("\(d.kind == .bill ? "Law it amends" : "Law challenged"): \(d.lawName)") }
        if !d.thesis.isEmpty { lines.append("\(d.kind == .bill ? "One subject" : "Thesis"): \(d.thesis)") }
        if !d.body.isEmpty { lines.append("Text so far:\n\(String(d.body.prefix(Theodore.inputLimit)))") }
        return lines.joined(separator: "\n")
    }

    /// A question or request answered in the chat.
    func ask(_ request: String, about draft: PostDraft) async {
        let trimmed = request.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !busy else { return }
        messages.append(Message(fromTheodore: false, text: trimmed))
        busy = true
        error = nil
        defer { busy = false }
        let prompt = "\(Self.describe(draft))\n\nRequest: \(trimmed)\n\nAnswer briefly."
        do {
            let reply = try await respondRecovering(prompt)
            messages.append(Message(fromTheodore: true, text: reply))
        } catch {
            self.error = Theodore.friendly(error)
        }
    }

    /// Writes or rewrites the draft's title, thesis and text.
    func write(_ request: String, from draft: PostDraft) async -> TheodoreDraft? {
        guard !busy else { return nil }
        messages.append(Message(fromTheodore: false, text: request))
        busy = true
        error = nil
        defer { busy = false }
        let shape = draft.kind == .bill
            ? "Write it as a bill: a short title section, findings, definitions if needed, the operative provisions, and an effective date. One subject only."
            : "Write it as an argument: thesis first, then reasons with [citation needed] where sources belong, the strongest objection, and an answer to it."
        let prompt = "\(Self.describe(draft))\n\nRequest: \(request)\n\n\(shape) Keep the text under 600 words."
        do {
            let result = try await session.respond(to: prompt, generating: TheodoreDraft.self).content
            messages.append(Message(fromTheodore: true, text: "I wrote that into your draft. Read it closely and make it yours; you can undo it."))
            return result
        } catch {
            self.error = Theodore.friendly(error)
            if String(describing: error).contains("exceededContextWindowSize") { resetSessionKeepingMessages() }
            return nil
        }
    }

    private func respondRecovering(_ prompt: String) async throws -> String {
        do {
            return try await session.respond(to: prompt).content
        } catch {
            // The model's memory filled up: start a fresh session and try once more.
            guard String(describing: error).contains("exceededContextWindowSize") else { throw error }
            resetSessionKeepingMessages()
            return try await session.respond(to: prompt).content
        }
    }

    private func resetSessionKeepingMessages() {
        session = LanguageModelSession(instructions: Theodore.writingInstructions)
    }
}
