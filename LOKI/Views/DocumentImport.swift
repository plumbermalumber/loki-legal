import SwiftUI
import PDFKit
import Vision
import UniformTypeIdentifiers
import Compression
import FoundationModels

// MARK: Reading the file

/// Pulls the text out of a PDF, Word (.docx), RTF or plain-text file, on this iPhone.
/// Scanned PDFs (pictures of pages) are read with Apple's text recognition, also on this iPhone.
/// Nothing is uploaded.
enum DocumentText {
    static let docx = UTType("org.openxmlformats.wordprocessingml.document") ?? .data
    static let types: [UTType] = [.pdf, docx, .rtf, .plainText, .utf8PlainText]

    enum Problem: LocalizedError {
        case unreadable, oldWord, empty
        var errorDescription: String? {
            switch self {
            case .unreadable: "LOKI couldn't read that file. Try saving it as a PDF or Word (.docx) file."
            case .oldWord: "That's an older Word file (.doc). In Word or Pages, save it as .docx or PDF, then import it."
            case .empty: "LOKI didn't find any text in that file."
            }
        }
    }

    static func read(_ url: URL) async throws -> String {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let data = try Data(contentsOf: url)
        let ext = url.pathExtension.lowercased()
        let text: String
        switch ext {
        case "pdf": text = try await pdf(data)
        case "docx": text = try word(data)
        case "doc": throw Problem.oldWord
        case "rtf":
            text = try NSAttributedString(data: data, options: [.documentType: NSAttributedString.DocumentType.rtf],
                                          documentAttributes: nil).string
        default: text = String(decoding: data, as: UTF8.self)
        }
        let clean = tidy(text)
        guard clean.count >= 20 else { throw Problem.empty }
        return clean
    }

    /// Even spacing: no runs of blank lines, no stray spaces at line ends.
    static func tidy(_ s: String) -> String {
        let lines = s.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        var out: [String] = []
        for l in lines where !(l.isEmpty && (out.last?.isEmpty ?? true)) { out.append(l) }
        return out.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // PDF: the text layer, or text recognition for scanned pages (up to 40 pages).
    private static func pdf(_ data: Data) async throws -> String {
        guard let doc = PDFDocument(data: data) else { throw Problem.unreadable }
        if let s = doc.string, s.trimmingCharacters(in: .whitespacesAndNewlines).count > 40 { return s }
        var pages: [String] = []
        for i in 0..<min(doc.pageCount, 40) {
            guard let page = doc.page(at: i) else { continue }
            let box = page.bounds(for: .mediaBox)
            let scale = 2000 / max(box.width, box.height, 1)
            let image = page.thumbnail(of: CGSize(width: box.width * scale, height: box.height * scale), for: .mediaBox)
            guard let cg = image.cgImage else { continue }
            pages.append(try await recognize(cg))
        }
        return pages.joined(separator: "\n\n")
    }

    private static func recognize(_ image: CGImage) async throws -> String {
        try await withCheckedThrowingContinuation { done in
            let request = VNRecognizeTextRequest { req, error in
                if let error { done.resume(throwing: error); return }
                let lines = (req.results as? [VNRecognizedTextObservation])?.compactMap { $0.topCandidates(1).first?.string } ?? []
                done.resume(returning: lines.joined(separator: "\n"))
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            do { try VNImageRequestHandler(cgImage: image).perform([request]) } catch { done.resume(throwing: error) }
        }
    }

    // Word (.docx): a zip file; the text is in word/document.xml.
    private static func word(_ data: Data) throws -> String {
        guard let xml = unzip(data, entry: "word/document.xml") else { throw Problem.unreadable }
        let reader = WordXML()
        let parser = XMLParser(data: xml)
        parser.delegate = reader
        guard parser.parse() else { throw Problem.unreadable }
        return reader.text
    }

    /// Reads one file out of a zip archive.
    private static func unzip(_ data: Data, entry: String) -> Data? {
        let b = [UInt8](data)
        func u16(_ o: Int) -> Int { o + 1 < b.count ? Int(b[o]) | Int(b[o + 1]) << 8 : 0 }
        func u32(_ o: Int) -> Int { o + 3 < b.count ? u16(o) | u16(o + 2) << 16 : 0 }
        // The directory at the end of the file lists everything inside.
        guard b.count > 22 else { return nil }
        var end = b.count - 22
        while end >= max(0, b.count - 66_000) && u32(end) != 0x0605_4b50 { end -= 1 }
        guard end >= 0, u32(end) == 0x0605_4b50 else { return nil }
        var p = u32(end + 16)
        for _ in 0..<u16(end + 10) {
            guard u32(p) == 0x0201_4b50 else { return nil }
            let method = u16(p + 10), packed = u32(p + 20), size = u32(p + 24)
            let nameLength = u16(p + 28), extra = u16(p + 30), comment = u16(p + 32), local = u32(p + 42)
            guard p + 46 + nameLength <= b.count else { return nil }
            let name = String(decoding: b[(p + 46)..<(p + 46 + nameLength)], as: UTF8.self)
            if name == entry {
                guard u32(local) == 0x0403_4b50 else { return nil }
                let start = local + 30 + u16(local + 26) + u16(local + 28)
                guard start + packed <= b.count, size > 0, size < 50_000_000 else { return nil }
                let raw = Array(b[start..<(start + packed)])
                if method == 0 { return Data(raw) }
                guard method == 8 else { return nil }
                var out = [UInt8](repeating: 0, count: size)
                let n = compression_decode_buffer(&out, size, raw, raw.count, nil, COMPRESSION_ZLIB)
                return n > 0 ? Data(out.prefix(n)) : nil
            }
            p += 46 + nameLength + extra + comment
        }
        return nil
    }
}

/// Collects the words from a Word document, one paragraph per line.
private final class WordXML: NSObject, XMLParserDelegate {
    var text = ""
    private var inText = false

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                qualifiedName: String?, attributes: [String: String]) {
        switch name {
        case "w:t": inText = true
        case "w:tab": text += "\t"
        case "w:br", "w:cr": text += "\n"
        default: break
        }
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        if name == "w:t" { inText = false }
        if name == "w:p" { text += "\n" }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if inText { text += string }
    }
}

// MARK: Filling the form

/// Fills what it can from the document's own words: title, kind, bill text or argument,
/// citations, the law it names, and a likely topic. Plain rules on this iPhone, no AI.
enum DocumentFill {
    struct Result {
        var filled: [String] = []
    }

    private static func first(_ pattern: String, in text: String, group: Int = 1) -> String? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              m.numberOfRanges > group, let r = Range(m.range(at: group), in: text) else { return nil }
        return String(text[r]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Words that point to a topic, and the topic.
    private static let topicHints: [(String, String)] = [
        ("qualified immunity|section 1983|§ ?1983", "Qualified Immunity & § 1983"),
        ("warrant|search and seizure|fourth amendment|geofence|surveillance", "4th Amendment"),
        ("sentenc|mandatory minimum|parole", "Sentencing"),
        ("prison|incarcerat|reentry|solitary", "Prisons & Reentry"),
        ("police|law enforcement officer|use of force", "Policing"),
        ("hearsay|admissib|evidence", "Evidence"),
        ("landlord|tenant|evict|rent", "Housing & Landlord-Tenant"),
        ("zoning", "Zoning"),
        ("immigra|deport|visa", "Immigration"),
        ("asylum|refugee", "Asylum & Refugees"),
        ("ballot|voter|voting|election", "Voting Rights"),
        ("free speech|freedom of speech|first amendment|the press", "1st Amendment: Speech & Press"),
        ("religio", "1st Amendment: Religion"),
        ("firearm|second amendment|\\bgun", "2nd Amendment"),
        ("employ|wage|overtime", "Employment"),
        ("union|collective bargaining", "Labor & Unions"),
        ("custody|divorce|child support|adoption", "Family Law"),
        ("estate|probate|\\bwill\\b|trust", "Estates & Probate"),
        ("contract|arbitrat", "Contracts & Arbitration"),
        ("negligen|personal injury|tort", "Personal Injury & Torts"),
        ("privacy|personal data|biometric", "Privacy & Technology"),
        ("artificial intelligence|algorithm", "AI & Algorithms"),
        ("copyright|patent|trademark", "Intellectual Property"),
        ("\\btax", "Tax"),
        ("bankrupt", "Bankruptcy"),
        ("antitrust|monopol|competition", "Antitrust & Competition"),
        ("consumer", "Consumer Protection"),
        ("securities|shareholder", "Securities"),
        ("corporat|board of directors", "Corporate Governance"),
        ("disabilit|ada\\b", "Disability Rights"),
        ("discriminat|equal protection", "14th Amendment: Equal Protection"),
        ("due process", "14th Amendment: Due Process"),
        ("cruel and unusual|eighth amendment|excessive bail|excessive fine", "8th Amendment"),
        ("right to counsel|speedy trial|jury trial|sixth amendment", "6th Amendment"),
        ("environment|pollut|emission|clean water|clean air", "Environmental Law"),
        ("school|student|education", "Education Law"),
        ("health|medical|hospital|medicaid|medicare", "Health Law"),
        ("drug|controlled substance|cannabis|marijuana", "Drug Policy"),
        ("license|licensing|occupational", "Licensing & Occupational Rules"),
        ("agency|rulemaking|administrative", "Administrative Law"),
    ]

    static func guessTopic(_ text: String) -> String? {
        let t = text.lowercased()
        var best: (String, Int)?
        for (pattern, topic) in topicHints {
            guard let re = try? NSRegularExpression(pattern: pattern) else { continue }
            let n = re.numberOfMatches(in: t, range: NSRange(t.startIndex..., in: t))
            if n > (best?.1 ?? 1) { best = (topic, n) }
        }
        return best?.0
    }

    static func apply(_ raw: String, to d: inout PostDraft) -> Result {
        var r = Result()
        let text = String(raw.prefix(60_000))
        let head = String(text.prefix(4000))

        // Bill or argument
        let looksLikeBill = first(#"(a bill\b|be it enacted|short title|^\s*sec(?:tion|\.)\s*1\b|an act to\b)"#, in: head) != nil
        if d.title.isEmpty && d.body.isEmpty {
            d.kind = looksLikeBill ? .bill : .argument
            r.filled.append(looksLikeBill ? "Bill" : "Argument")
        }

        // Title: a bill's short title, else the first real line.
        let shortTitle = first(#"may be cited as (?:the )?[\"“']?([^\"”'\n]{5,120}?)[\"”'.]"#, in: text)
        let lines = text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let firstLine = lines.first { l in
            (5...140).contains(l.count)
                && first(#"^(a bill|an act|section|sec\.|be it enacted|\d+(st|nd|rd|th) congress|in the )"#, in: l, group: 0) == nil
        }
        if let title = (shortTitle.map { $0.lowercased().hasPrefix("the ") ? $0 : "The " + $0 }) ?? firstLine {
            d.title = String(title.prefix(140))
            r.filled.append("Title")
        }

        // Thesis: what the bill does ("A BILL To ..."), or the argument's opening sentence.
        if d.thesis.isEmpty {
            if looksLikeBill, let purpose = first(#"\b(?:a bill|an act)\s+(to\s[^;\n]{10,400}?)(?:\.|;|\n|be it enacted)"#, in: head) {
                d.thesis = purpose.prefix(1).uppercased() + purpose.dropFirst()
                r.filled.append("What this bill does")
            } else if !looksLikeBill, let para = lines.first(where: { $0.count > 60 && $0 != firstLine }),
                      let sentence = para.split(separator: ".", maxSplits: 1).first, sentence.count >= 10 {
                d.thesis = String(sentence.prefix(1000)) + "."
                r.filled.append("Thesis")
            }
        }

        // The text itself.
        var body = text
        if let firstLine, body.hasPrefix(firstLine) { body = String(body.dropFirst(firstLine.count)).trimmingCharacters(in: .whitespacesAndNewlines) }
        d.body = body
        r.filled.append(looksLikeBill ? "Bill text" : "Argument")

        // Citations, using the same patterns as the writing check.
        let found = WritingReport.make(text, bill: looksLikeBill).citations
        let existing = Set(d.citations.map { $0.lowercased() })
        let added = found.filter { !existing.contains($0.lowercased()) }
        if !added.isEmpty {
            let current = d.citationsText.trimmingCharacters(in: .whitespacesAndNewlines)
            d.citationsText = ([current].filter { !$0.isEmpty } + added).joined(separator: "\n")
            r.filled.append("\(added.count) citation\(added.count == 1 ? "" : "s")")
        }

        // The law it's about, and where it comes from.
        if d.lawName.isEmpty, let code = found.first(where: { $0.contains("U.S.C.") || $0.contains("C.F.R.") }) {
            d.lawName = code
            d.lawType = code.contains("C.F.R.") ? "Regulation" : "Statute"
            d.level = "Federal"
            r.filled.append("Law: \(code)")
        }
        if d.level.isEmpty {
            if first(#"(congress|united states code|u\.s\.c\.|federal)"#, in: head, group: 0) != nil {
                d.level = "Federal"
                r.filled.append("Federal")
            } else if let state = Legal.states.first(where: { s in
                first("(state of \(s)|\(s) (legislature|general assembly|senate|house))", in: head, group: 0) != nil
            }) {
                d.level = "State"
                d.state = state
                r.filled.append("State: \(state)")
            }
        }

        // A likely topic.
        if d.category.isEmpty, let topic = guessTopic(text) {
            d.category = topic
            r.filled.append("Topic: \(topic) (a guess)")
        }
        return r
    }
}

extension Theodore {
    /// Fills the rest of the form from an imported document. The document's text stays as written.
    static func fillForm(fromDocument text: String) async throws -> FormFill {
        let session = Theodore.session(writingInstructions)
        let categories = Legal.groups.flatMap { $0.categories }.joined(separator: "; ")
        let prompt = """
        Fill out LOKI's form from this document. Use only what the document says; leave a field empty \
        if it doesn't say. Leave body empty (LOKI keeps the document's own text). Never invent a citation.
        category must be one of: \(categories)

        Document:
        \(String(text.prefix(inputLimit)))
        """
        let options = GenerationOptions(temperature: 0.2, maximumResponseTokens: 700)
        return try await offMain { try await Theodore.structured(session, prompt, FormFill.self, options) }
    }
}

// MARK: The button on Write

/// "Have it in Word or a PDF?" Imports the file into this form.
struct ImportDocumentCard: View {
    @Binding var draft: PostDraft
    @State private var picking = false
    @State private var confirm: URL?
    @State private var working = false
    @State private var error: String?
    @State private var filled: [String] = []
    @State private var undo: PostDraft?
    @State private var text = ""
    @State private var theodoreBusy = false

    var body: some View {
        // One slim row; it only grows after an import, to show what was filled.
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "doc.text").font(.system(size: 17)).foregroundStyle(Color.lokiAccent)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Already written it?").font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiInk)
                    Text("PDF or Word. Read on this iPhone.")
                        .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                        .lineLimit(1).minimumScaleFactor(0.85)
                }
                Spacer(minLength: 6)
                Button { picking = true } label: {
                    HStack(spacing: 6) {
                        if working { ProgressView().controlSize(.small).tint(Color.lokiInk) }
                        Text(working ? "Reading…" : "Import").font(LokiFont.uiBold(14))
                    }
                    .padding(.horizontal, 4)
                    .frame(minHeight: 30)
                }
                .buttonStyle(.glass)
                .disabled(working)
                .accessibilityLabel("Import a PDF or Word file")
            }
            ErrorLine(text: error)
            if !filled.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Filled in from your file: " + filled.joined(separator: ", ") + ". Check each field before you publish.")
                        .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                    if Theodore.isReady && !draft.theodoreUsed {
                        Button { askTheodore() } label: {
                            HStack(spacing: 6) {
                                if theodoreBusy { ProgressView().tint(Color.lokiBrass) }
                                Label("Let Theodore fill in the rest", systemImage: "sparkles").font(LokiFont.ui(14))
                            }
                        }
                        .disabled(theodoreBusy)
                        Text("Uses AI, so your post will be labeled AI-assisted. Your text stays as you wrote it.")
                            .font(LokiFont.ui(11, relativeTo: .caption2)).foregroundStyle(Color.lokiMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if undo != nil {
                        Button {
                            if let undo { draft = undo }
                            undo = nil
                            filled = []
                        } label: {
                            Label("Undo the import", systemImage: "arrow.uturn.backward").font(LokiFont.ui(14))
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lokiSurface(radius: 16)
        .fileImporter(isPresented: $picking, allowedContentTypes: DocumentText.types + [UTType(filenameExtension: "doc") ?? .data]) { result in
            guard case .success(let url) = result else { return }
            if draft.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { load(url) } else { confirm = url }
        }
        .confirmationDialog("Replace the text you've written?", isPresented: Binding(
            get: { confirm != nil }, set: { if !$0 { confirm = nil } }), titleVisibility: .visible) {
            Button("Replace it") { if let url = confirm { load(url) }; confirm = nil }
            Button("Cancel", role: .cancel) { confirm = nil }
        } message: {
            Text("The file's text replaces what's in the box. You can undo it right after.")
        }
    }

    private func load(_ url: URL) {
        working = true
        error = nil
        Task {
            do {
                let read = try await DocumentText.read(url)
                text = read
                undo = draft
                var d = draft
                filled = DocumentFill.apply(read, to: &d).filled
                draft = d
            } catch {
                self.error = (error as? LocalizedError)?.errorDescription ?? DocumentText.Problem.unreadable.errorDescription
            }
            working = false
        }
    }

    private func askTheodore() {
        theodoreBusy = true
        Task {
            do {
                var f = try await Theodore.fillForm(fromDocument: text)
                f.body = ""
                draft.aiAssisted = true
                draft.theodoreUsed = true
                TheodorePanel.apply(f, to: &draft)
                filled.append("the rest by Theodore (AI)")
            } catch {
                self.error = Theodore.friendly(error)
            }
            theodoreBusy = false
        }
    }
}
