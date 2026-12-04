import SwiftUI
import UIKit
import CoreText
import QuickLook

/// Exports a bill as a PDF laid out like a real one: a cover block ("A BILL / To ..."), the
/// enacting clause, numbered lines down the left margin (starting again on each page), section
/// headings, and indented subsections. It's clearly marked as a model bill written on LOKI,
/// not introduced legislation, and AI-assisted when it was. Made entirely on the iPhone.
enum BillPDF {
    struct Bill {
        var title: String
        var purpose: String
        var body: String
        var level: String
        var place: String
        var aiAssisted: Bool
        var byline: String?
    }

    static func bill(from post: Post) -> Bill {
        Bill(title: post.title, purpose: post.thesis, body: post.body,
             level: post.jurisdictionLevel, place: post.jurisdictionPlace,
             aiAssisted: post.aiAssisted, byline: post.anonymous ? nil : post.authorName)
    }

    static func bill(from d: PostDraft) -> Bill {
        let place: String
        switch d.level {
        case "State": place = d.state
        case "Local": place = [d.city, d.state].filter { !$0.isEmpty }.joined(separator: ", ")
        case "Tribal": place = d.nation
        default: place = ""
        }
        return Bill(title: d.title, purpose: d.thesis, body: d.body, level: d.level, place: place,
                    aiAssisted: d.aiAssisted == true, byline: nil)
    }

    // MARK: Layout

    private static let page = CGRect(x: 0, y: 0, width: 612, height: 792)   // US Letter
    private static let left: CGFloat = 108          // text starts here; line numbers sit to its left
    private static let right: CGFloat = 72
    private static let top: CGFloat = 72
    private static let bottom: CGFloat = 90
    private static let lineHeight: CGFloat = 24     // double spaced, like a printed bill
    private static let indentStep: CGFloat = 22

    private static func font(_ name: String, _ size: CGFloat) -> UIFont { UIFont(name: name, size: size) ?? .systemFont(ofSize: size) }
    private static let regular = font("TimesNewRomanPSMT", 12.5)
    private static let bold = font("TimesNewRomanPS-BoldMT", 12.5)
    private static let italic = font("TimesNewRomanPS-ItalicMT", 12.5)
    private static let small = font("TimesNewRomanPSMT", 9)
    private static let ink = UIColor.black
    private static let muted = UIColor(white: 0.35, alpha: 1)

    private struct Line { let ct: CTLine; let x: CGFloat }

    static func make(_ bill: Bill) -> URL? {
        let local = bill.level == "Local"
        let width = page.width - left - right

        // The cover block, drawn above the numbered lines on page 1.
        let cover = NSMutableAttributedString()
        let center = NSMutableParagraphStyle(); center.alignment = .center; center.paragraphSpacing = 6
        func addCover(_ s: String, _ f: UIFont, _ c: UIColor = ink, spacing: CGFloat = 6) {
            let p = center.mutableCopy() as! NSMutableParagraphStyle; p.paragraphSpacing = spacing
            cover.append(NSAttributedString(string: s + "\n", attributes: [.font: f, .foregroundColor: c, .paragraphStyle: p]))
        }
        addCover("MODEL BILL · WRITTEN ON LOKI · NOT INTRODUCED LEGISLATION", font("TimesNewRomanPSMT", 8.5), muted, spacing: 14)
        if !bill.title.isEmpty { addCover(bill.title, font("TimesNewRomanPS-BoldMT", 15), spacing: 16) }
        addCover(local ? "AN ORDINANCE" : "A BILL", font("TimesNewRomanPS-BoldMT", 22), spacing: 10)
        if !bill.purpose.isEmpty { addCover(purposeLine(bill.purpose), italic, spacing: 6) }
        var meta: [String] = []
        if !bill.place.isEmpty { meta.append(bill.place) } else if !bill.level.isEmpty, bill.level != "Not sure" { meta.append(bill.level) }
        if let by = bill.byline, !by.isEmpty { meta.append("Drafted by \(by)") }
        meta.append(Date().formatted(date: .long, time: .omitted))
        addCover(meta.joined(separator: " · "), small, muted, spacing: 4)
        let coverHeight = ceil(cover.boundingRect(with: CGSize(width: width, height: 1000),
                                                  options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).height) + 24

        // Every numbered line, broken to fit.
        var lines: [Line] = []
        func addParagraph(_ text: String, _ f: UIFont, indent: CGFloat, firstExtra: CGFloat) {
            let attr = NSAttributedString(string: text, attributes: [.font: f, .foregroundColor: ink])
            let typesetter = CTTypesetterCreateWithAttributedString(attr as CFAttributedString)
            var start = 0
            var first = true
            while start < attr.length {
                let x = left + indent + (first ? firstExtra : 0)
                let count = CTTypesetterSuggestLineBreak(typesetter, start, Double(page.width - right - x))
                guard count > 0 else { break }
                lines.append(Line(ct: CTTypesetterCreateLine(typesetter, CFRange(location: start, length: count)), x: x))
                start += count
                first = false
            }
        }
        addParagraph(enactingClause(bill), italic, indent: 0, firstExtra: indentStep)
        for raw in bill.body.components(separatedBy: .newlines) {
            let text = clean(raw)
            guard !text.isEmpty else { continue }
            if isHeading(text) {
                addParagraph(text, bold, indent: 0, firstExtra: indentStep)
            } else {
                let level = depth(text)
                addParagraph(text, regular, indent: CGFloat(level) * indentStep, firstExtra: indentStep)
            }
        }

        // Pages: page 1 starts below the cover.
        let perPage = Int((page.height - top - bottom) / lineHeight)
        let firstPage = max(4, Int((page.height - top - coverHeight - bottom) / lineHeight))
        var pages: [[Line]] = []
        var rest = lines[...]
        pages.append(Array(rest.prefix(firstPage))); rest = rest.dropFirst(firstPage)
        while !rest.isEmpty { pages.append(Array(rest.prefix(perPage))); rest = rest.dropFirst(perPage) }

        let renderer = UIGraphicsPDFRenderer(bounds: page, format: {
            let f = UIGraphicsPDFRendererFormat()
            f.documentInfo = [kCGPDFContextTitle as String: bill.title, kCGPDFContextCreator as String: "LOKI"]
            return f
        }())
        let data = renderer.pdfData { ctx in
            for (index, pageLines) in pages.enumerated() {
                ctx.beginPage()
                let cg = ctx.cgContext
                var y = top
                if index == 0 {
                    cover.draw(with: CGRect(x: left, y: top, width: width, height: coverHeight),
                               options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
                    y += coverHeight
                }
                // The rule between the line numbers and the text.
                cg.setStrokeColor(UIColor(white: 0.75, alpha: 1).cgColor)
                cg.setLineWidth(0.5)
                cg.move(to: CGPoint(x: left - 12, y: y - 6))
                cg.addLine(to: CGPoint(x: left - 12, y: y + CGFloat(max(pageLines.count, 1)) * lineHeight - 6))
                cg.strokePath()

                for (n, line) in pageLines.enumerated() {
                    let baseline = y + CGFloat(n) * lineHeight + 14
                    let number = NSAttributedString(string: "\(n + 1)", attributes: [.font: small, .foregroundColor: muted])
                    let size = number.size()
                    number.draw(at: CGPoint(x: left - 20 - size.width, y: baseline - 10))
                    cg.saveGState()
                    cg.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
                    cg.textPosition = CGPoint(x: line.x, y: baseline)
                    CTLineDraw(line.ct, cg)
                    cg.restoreGState()
                }

                var foot = "Page \(index + 1) of \(pages.count) · Model bill written on LOKI · Not legal advice"
                if bill.aiAssisted { foot += " · AI-assisted" }
                let footer = NSAttributedString(string: foot, attributes: [.font: small, .foregroundColor: muted])
                footer.draw(at: CGPoint(x: (page.width - footer.size().width) / 2, y: page.height - 50))
            }
        }

        let safe = bill.title.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(separator: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(safe.isEmpty ? "Bill" : String(safe.prefix(50))).pdf")
        do { try data.write(to: url, options: .completeFileProtection); return url } catch { return nil }
    }

    // MARK: Text helpers

    /// "Bans geofence warrants." becomes "To ban geofence warrants." when it reads naturally;
    /// otherwise the sentence is kept as written.
    private static func purposeLine(_ purpose: String) -> String {
        let p = purpose.trimmingCharacters(in: .whitespacesAndNewlines)
        if p.lowercased().hasPrefix("to ") { return p }
        let words = p.split(separator: " ", maxSplits: 1).map(String.init)
        guard let verb = words.first, words.count == 2, verb.count > 3, verb.hasSuffix("s"), verb.first?.isUppercase == true,
              !verb.hasSuffix("ss") else { return p }
        var base = String(verb.dropLast()).lowercased()
        if base.hasSuffix("ie") { base = String(base.dropLast(2)) + "y" }        // "Applies" -> "apply"
        else if base.hasSuffix("ze") || base.hasSuffix("se") || base.hasSuffix("ce") || base.hasSuffix("ge") || base.hasSuffix("ve") {}
        else if base.hasSuffix("che") || base.hasSuffix("she") || base.hasSuffix("xe") || base.hasSuffix("sse") { base = String(base.dropLast()) }  // "Establishes" -> "establish"
        return "To \(base) \(words[1])"
    }

    private static func enactingClause(_ bill: Bill) -> String {
        switch bill.level {
        case "Federal":
            return "Be it enacted by the Senate and House of Representatives of the United States of America in Congress assembled,"
        case "State":
            let state = bill.place.isEmpty || bill.place == "Not sure" ? "this State" : "the State of \(bill.place)"
            return "Be it enacted by the Legislature of \(state):"
        case "Local":
            let city = bill.place.split(separator: ",").first.map(String.init) ?? ""
            return city.isEmpty ? "Be it ordained by the governing body:" : "Be it ordained by the governing body of \(city):"
        case "Tribal":
            return bill.place.isEmpty ? "Be it enacted by the Tribal Council:" : "Be it enacted by the Tribal Council of the \(bill.place):"
        default:
            return "Be it enacted by the legislative body:"
        }
    }

    /// Strips markdown a model might add.
    private static func clean(_ s: String) -> String {
        var t = s.trimmingCharacters(in: .whitespaces)
        while t.hasPrefix("#") { t.removeFirst() }
        t = t.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "__", with: "")
        if t.hasPrefix("- ") || t.hasPrefix("* ") { t.removeFirst(2) }
        return t.trimmingCharacters(in: .whitespaces)
    }

    private static func isHeading(_ s: String) -> Bool {
        let u = s.uppercased()
        return (u.hasPrefix("SECTION ") || u.hasPrefix("SEC. ") || u.hasPrefix("ARTICLE ") || u.hasPrefix("TITLE "))
            && s.count < 120
    }

    /// (a) is one step in, (1) two, (A) three, (ii) four. A lone (i) reads as a letter.
    private static func depth(_ s: String) -> Int {
        guard s.hasPrefix("("), let close = s.firstIndex(of: ")") else { return 0 }
        let mark = String(s[s.index(after: s.startIndex)..<close])
        if mark.allSatisfy(\.isNumber) { return 2 }
        if ["ii", "iii", "iv", "vi", "vii", "viii", "ix"].contains(mark) { return 4 }
        if mark.count == 1, let c = mark.first {
            if c.isLowercase { return 1 }
            if c.isUppercase { return 3 }
        }
        return 1
    }
}

/// "Export as a bill": makes the PDF and opens it; its share button saves it to Files,
/// prints it, or sends it anywhere.
struct BillExportButton: View {
    let make: () -> BillPDF.Bill
    var label = "Export as a bill (PDF)"
    @State private var url: URL?

    var body: some View {
        Button {
            url = BillPDF.make(make())
        } label: {
            Label(label, systemImage: "doc.text")
        }
        .quickLookPreview($url)
        .accessibilityHint("Makes a PDF with numbered lines, like a printed bill")
    }
}
