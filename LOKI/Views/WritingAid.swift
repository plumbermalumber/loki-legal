import SwiftUI
import UIKit

/// Plain rules (not AI) that look over a draft: length, reading level, legalese, very long
/// sentences, and citations typed into the text. Runs on this iPhone and sends nothing.
struct WritingReport: Equatable, Sendable {
    struct Swap: Equatable, Identifiable, Sendable {
        let phrase: String
        let plain: String
        let count: Int
        var id: String { phrase }
    }

    var words = 0
    var minutes = 0
    var grade: Int?
    var swaps: [Swap] = []
    /// The first few words of each sentence over the limit.
    var longSentences: [String] = []
    var citations: [String] = []

    static let longSentence = 40

    var tipCount: Int { swaps.count + longSentences.count }

    /// Old-fashioned legal wording and plainer words that mean the same.
    static let legalese: [(String, String)] = [
        ("heretofore", "until now"), ("hereinafter", "from now on"), ("aforementioned", "this"),
        ("aforesaid", "this"), ("said party", "that party"), ("pursuant to", "under"),
        ("in the event that", "if"), ("prior to", "before"), ("subsequent to", "after"),
        ("notwithstanding the fact that", "although"), ("due to the fact that", "because"),
        ("in order to", "to"), ("with respect to", "about"), ("for the purpose of", "to"),
        ("at this point in time", "now"), ("is able to", "can"), ("in lieu of", "instead of"),
        ("inter alia", "among other things"), ("whereby", "by which"), ("wherein", "where"),
        ("forthwith", "right away"), ("utilize", "use"), ("commence", "begin"),
        ("null and void", "void"), ("cease and desist", "stop"), ("until such time as", "until")
    ]

    /// Case reporters (585 U.S. 296, 99 F.4th 12, 120 S. Ct. 1) and federal code (18 U.S.C. § 2703).
    private static let citationPatterns: [NSRegularExpression] = [
        #"\b\d{1,4}\s+(?:U\.\s?S\.|S\.\s?Ct\.|L\.\s?Ed\.(?:\s?2d)?|F\.\s?Supp\.(?:\s?[234]d)?|F\.\s?App'x|F\.(?:\s?(?:2d|3d|4th))?|[A-Z][a-z]{0,6}\.(?:\s?[A-Z][a-z]{0,6}\.){0,2}(?:\s?(?:2d|3d|4th|5th))?)\s+\d{1,5}(?:\s*\([^)]{0,30}\d{4}\))?"#,
        #"\b\d{1,3}\s+(?:U\.S\.C\.|C\.F\.R\.)\s*§{1,2}\s*[\d.]+[a-z0-9()-]*"#
    ].compactMap { try? NSRegularExpression(pattern: $0) }

    static func make(_ text: String, bill: Bool) -> WritingReport {
        var r = WritingReport()
        let wordList = text.split { $0.isWhitespace || $0.isNewline }.filter { $0.contains { $0.isLetter || $0.isNumber } }
        r.words = wordList.count
        guard r.words > 0 else { return r }
        r.minutes = max(1, Int((Double(r.words) / 230).rounded()))

        let sentences = splitSentences(text)
        if r.words >= 60, !sentences.isEmpty {
            let syllables = wordList.reduce(0) { $0 + syllableCount(String($1)) }
            let fk = 0.39 * Double(r.words) / Double(sentences.count) + 11.8 * Double(syllables) / Double(r.words) - 15.59
            r.grade = min(20, max(1, Int(fk.rounded())))
        }

        let ns = text as NSString
        let all = NSRange(location: 0, length: ns.length)
        var found: [String] = []
        for re in citationPatterns {
            for m in re.matches(in: text, range: all) {
                let c = ns.substring(with: m.range).trimmingCharacters(in: .whitespaces)
                if !found.contains(c) { found.append(c) }
            }
        }
        r.citations = Array(found.prefix(20))

        // Bills are written in legal drafting style on purpose, so only arguments get plain-language tips.
        guard !bill else { return r }
        for (phrase, plain) in legalese {
            let n = matches(of: phrase, in: text).count
            if n > 0 { r.swaps.append(Swap(phrase: phrase, plain: plain, count: n)) }
        }
        r.longSentences = sentences
            .filter { $0.split(separator: " ").count > longSentence }
            .prefix(3)
            .map { $0.split(separator: " ").prefix(6).joined(separator: " ") + "…" }
        return r
    }

    /// Whole-word, any-case matches of a phrase.
    static func matches(of phrase: String, in text: String) -> [NSTextCheckingResult] {
        let pattern = "\\b" + NSRegularExpression.escapedPattern(for: phrase).replacingOccurrences(of: " ", with: "\\s+") + "\\b"
        guard let re = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return [] }
        return re.matches(in: text, range: NSRange(location: 0, length: (text as NSString).length))
    }

    /// Replaces every use of a phrase, keeping a capital letter where it started a sentence.
    static func replacing(_ phrase: String, with plain: String, in text: String) -> String {
        let ns = NSMutableString(string: text)
        for m in matches(of: phrase, in: text).reversed() {
            let old = ns.substring(with: m.range)
            var new = plain
            if old.first?.isUppercase == true { new = new.prefix(1).uppercased() + new.dropFirst() }
            ns.replaceCharacters(in: m.range, with: new)
        }
        return ns as String
    }

    private static func splitSentences(_ text: String) -> [String] {
        var out: [String] = []
        text.enumerateSubstrings(in: text.startIndex..., options: .bySentences) { s, _, _, _ in
            if let s = s?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty { out.append(s) }
        }
        return out
    }

    private static func syllableCount(_ word: String) -> Int {
        let w = word.lowercased().filter(\.isLetter)
        guard !w.isEmpty else { return 1 }
        let vowels: Set<Character> = ["a", "e", "i", "o", "u", "y"]
        var count = 0
        var previousVowel = false
        for ch in w {
            let v = vowels.contains(ch)
            if v && !previousVowel { count += 1 }
            previousVowel = v
        }
        if w.hasSuffix("e") && !w.hasSuffix("le") && count > 1 { count -= 1 }
        return max(1, count)
    }
}

/// Under the main writing box: a one-line summary, tips you can open, Zelda for citations
/// spotted in the text, and Theodore's optional proofread.
struct WritingAid: View {
    @Binding var draft: PostDraft
    @State private var report = WritingReport()
    @State private var open = false
    @State private var fixes: [ProofFix] = []
    @State private var proofreading = false
    @State private var proofreadDone = false
    @State private var error: String?

    private var bill: Bool { draft.kind == .bill }
    private var newCitations: [String] {
        let listed = Set(draft.citations.map { $0.lowercased() })
        return report.citations.filter { c in !listed.contains { $0.contains(c.lowercased()) } }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if report.words > 0 {
                HStack(spacing: 6) {
                    Text(summary)
                        .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                    Spacer(minLength: 4)
                    if report.tipCount > 0 || !newCitations.isEmpty || Theodore.isReady {
                        Button(open ? "Hide" : tipsLabel) {
                            withAnimation(.smooth) { open.toggle() }
                        }
                        .font(LokiFont.uiBold(13, relativeTo: .footnote))
                    }
                }
            }
            if open { details.transition(.opacity) }
        }
        .task(id: "\(draft.body)|\(bill)") {
            // Waits for a pause in typing, so the check never slows the keyboard.
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled else { return }
            let text = draft.body, isBill = bill
            let r = await Task.detached(priority: .utility) { WritingReport.make(text, bill: isBill) }.value
            if r != report { report = r }
        }
    }

    private var summary: String {
        var parts = ["\(report.words) words", "\(report.minutes) min read"]
        if let g = report.grade { parts.append("reads at grade \(g)") }
        return parts.joined(separator: " · ")
    }

    private var tipsLabel: String {
        let n = report.tipCount + (newCitations.isEmpty ? 0 : 1)
        return n == 0 ? "Check writing" : "\(n) \(n == 1 ? "tip" : "tips")"
    }

    @ViewBuilder private var details: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Plain rules on this iPhone. Not AI.", systemImage: "checkmark.shield")
                .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)

            if let g = report.grade, g > 12, !bill {
                tip("Reads at grade \(g). Shorter sentences and everyday words make it easier for anyone to follow. Aim for 12 or under.")
            }

            if !report.swaps.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(text: "Plainer words")
                    ForEach(report.swaps) { s in
                        HStack(alignment: .firstTextBaseline) {
                            Text("“\(s.phrase)” → “\(s.plain)”\(s.count > 1 ? " (\(s.count)×)" : "")")
                                .font(LokiFont.serif(15)).foregroundStyle(Color.lokiInk)
                            Spacer(minLength: 6)
                            Button("Change") {
                                draft.body = WritingReport.replacing(s.phrase, with: s.plain, in: draft.body)
                            }
                            .font(LokiFont.uiBold(13, relativeTo: .footnote))
                        }
                    }
                }
            }

            if !report.longSentences.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    SectionLabel(text: "Long sentences")
                    Text("Over \(WritingReport.longSentence) words. Try splitting them in two.")
                        .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                    ForEach(report.longSentences, id: \.self) { s in
                        Text(s).font(LokiFont.serif(15)).foregroundStyle(Color.lokiInk)
                    }
                }
            }

            if !newCitations.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(text: "Citations in your text")
                    ZeldaPanel(citations: newCitations)
                    Button("Add them to your citations list") {
                        let extra = newCitations.joined(separator: "\n")
                        draft.citationsText += (draft.citationsText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "" : "\n") + extra
                    }
                    .font(LokiFont.uiBold(13, relativeTo: .footnote))
                }
            }

            if report.tipCount == 0 && newCitations.isEmpty {
                Text("No tips. Nice and clear.").font(LokiFont.ui(13)).foregroundStyle(Color.lokiMuted)
            }

            if Theodore.isReady { proofreadArea }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lokiSurface()
    }

    // MARK: Theodore proofreads (AI, optional)

    @ViewBuilder private var proofreadArea: some View {
        Divider().overlay(Color.lokiLine)
        VStack(alignment: .leading, spacing: 8) {
            Button { proofread() } label: {
                Label(proofreadDone ? "Proofread again" : "Proofread with Theodore", systemImage: "sparkles")
                    .font(LokiFont.uiBold(14))
            }
            .buttonStyle(.glass)
            .disabled(proofreading || report.words < 5)
            Text(draft.aiAssisted == true
                 ? "Spelling, grammar and punctuation only. You accept each fix."
                 : "✦ AI. Spelling, grammar and punctuation only, and you accept each fix. If you accept any, your post is labeled “AI proofread” instead of “Written without AI.”")
                .font(LokiFont.ui(12, relativeTo: .caption))
                .foregroundStyle(draft.aiAssisted == true ? Color.lokiMuted : Color.lokiBrass)
                .fixedSize(horizontal: false, vertical: true)
            if proofreading {
                HStack(spacing: 8) {
                    ProgressView().tint(Color.lokiBrass)
                    Text("Theodore is reading…").font(LokiFont.ui(13)).foregroundStyle(Color.lokiMuted)
                }
            }
            ErrorLine(text: error)
            if proofreadDone && fixes.isEmpty && !proofreading {
                Text("Theodore found nothing to fix. He can miss things.")
                    .font(LokiFont.ui(13)).foregroundStyle(Color.lokiMuted)
            }
            ForEach(Array(fixes.enumerated()), id: \.offset) { i, f in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(f.original).strikethrough().foregroundStyle(Color.lokiMuted)
                        Text("→")
                        Text(f.fixed).foregroundStyle(Color.lokiInk)
                    }
                    .font(LokiFont.serif(15))
                    if !f.reason.isEmpty {
                        Text(f.reason).font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                    }
                    HStack(spacing: 16) {
                        Button("Accept") { accept(i) }.font(LokiFont.uiBold(13, relativeTo: .footnote))
                        Button("Skip") { fixes.remove(at: i) }.font(LokiFont.ui(13, relativeTo: .footnote))
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func proofread() {
        proofreading = true
        error = nil
        fixes = []
        let text = draft.body
        Task {
            do {
                fixes = try await Theodore.proofread(text)
                proofreadDone = true
            } catch {
                self.error = Theodore.friendly(error)
            }
            proofreading = false
        }
    }

    private func accept(_ i: Int) {
        guard fixes.indices.contains(i) else { return }
        let f = fixes.remove(at: i)
        guard let range = draft.body.range(of: f.original) else { return }
        draft.body.replaceSubrange(range, with: f.fixed)
        if draft.aiAssisted != true { draft.aiProofread = true }
    }

    private func tip(_ text: String) -> some View {
        Text(text).font(LokiFont.ui(13)).foregroundStyle(Color.lokiInk)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: Legal symbols above the keyboard

extension UIResponder {
    private nonisolated(unsafe) static weak var found: UIResponder?
    @objc private func loki_report(_ sender: Any?) { UIResponder.found = self }

    /// Types text where the cursor is, in whichever box is being edited.
    @MainActor static func typeAtCursor(_ text: String) {
        found = nil
        UIApplication.shared.sendAction(#selector(UIResponder.loki_report(_:)), to: nil, from: nil, for: nil)
        (found as? UIKeyInput)?.insertText(text)
    }
}
