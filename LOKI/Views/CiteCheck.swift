import SwiftUI
import VisionKit

/// Cite check: Zelda checks that a citation is written correctly and that it's real,
/// against as many independent public sources as fit it (three or more where they exist).
/// Not AI. Type it, paste it, or point the camera at it.
struct CiteCheckSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var text = ""
    @State private var scanning = false
    @State private var choices: [String] = []
    @State private var working = false
    @State private var error: String?
    @State private var result: Zelda.Verification?
    @State private var format: CiteFormat.Report?
    @FocusState private var focused: Bool
    @AppStorage(PrivateMode.key) private var privateMode = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 10) {
                        Image(systemName: "text.viewfinder").font(.system(size: 22)).foregroundStyle(Color.lokiAccent)
                            .accessibilityHidden(true)
                        Text("Zelda checks that a citation is written correctly and that it's real, against at least three public sources where they exist. Not AI.")
                            .font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if DataScannerViewController.isSupported {
                        Button { scanning = true } label: {
                            Label("Scan with the camera", systemImage: "camera.viewfinder")
                                .font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 36)
                        }
                        .buttonStyle(.glass)
                    }

                    if !choices.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionLabel(text: "Found in the scan · tap one")
                            ForEach(choices, id: \.self) { c in
                                Button {
                                    text = c
                                    choices = []
                                    check()
                                } label: {
                                    Text(c).font(LokiFont.serif(15)).foregroundStyle(Color.lokiInk)
                                        .multilineTextAlignment(.leading)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(10)
                                        .lokiSurface(radius: 10, interactive: true)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    LokiField(label: "Citation", text: $text,
                              prompt: "e.g. Brown v. Board of Education, 347 U.S. 483 (1954)",
                              axis: .vertical, focus: $focused, lines: 1...3)

                    if privateMode {
                        Text("Private mode is on, so Zelda only checks how it's written. Checking that it's real sends the citation text to public sources. Turn Private mode off in Settings for that.")
                            .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    PrimaryButton(title: "Check it", busy: working) { check() }
                        .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).count < 5 || working)

                    ErrorLine(text: error)

                    if let format { formatCard(format) }
                    if let result { sourcesCard(result) }

                    Text("Only the citation text is sent, through LOKI's server, to the public sources listed. The camera image never leaves this iPhone. Always read the source itself before you rely on it.")
                        .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(20)
            }
            .lokiBackdrop()
            .scrollDismissesKeyboard(.interactively)
            .keyboardDoneButton()
            .navigationTitle("Cite check")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
        .fullScreenCover(isPresented: $scanning) {
            CiteScannerScreen { scanned in
                scanning = false
                take(scanned)
            }
        }
    }

    // MARK: Results

    private func formatCard(_ f: CiteFormat.Report) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(f.notes.isEmpty ? "Written correctly" : "How it's written",
                  systemImage: f.notes.isEmpty ? "checkmark.circle" : "pencil.circle")
                .font(LokiFont.uiBold(15))
                .foregroundStyle(f.notes.isEmpty ? Color.lokiOK : Color.lokiWarn)
            if f.notes.isEmpty {
                Text("The reporter, section sign and spacing look right.")
                    .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
            } else {
                ForEach(f.notes, id: \.self) { n in
                    Text("• " + n).font(LokiFont.ui(14)).foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if f.suggested != f.original {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Suggested").font(LokiFont.uiBold(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                        Text(f.suggested).font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk).textSelection(.enabled)
                        Button {
                            UIPasteboard.general.string = f.suggested
                        } label: {
                            Label("Copy", systemImage: "doc.on.doc").font(LokiFont.ui(13))
                        }
                    }
                    .padding(.top, 4)
                }
                Text("Based on common Bluebook forms. Your school or court may want a different style.")
                    .font(LokiFont.ui(11, relativeTo: .caption2)).foregroundStyle(Color.lokiMuted)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lokiSurface()
    }

    private func sourcesCard(_ r: Zelda.Verification) -> some View {
        let v = verdict(r)
        return VStack(alignment: .leading, spacing: 10) {
            Label(v.title, systemImage: v.symbol).font(LokiFont.uiBold(16)).foregroundStyle(v.tint)
            Text(v.note).font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiInk)
                .fixedSize(horizontal: false, vertical: true)
            if let mismatch = mismatch(r) {
                Label(mismatch, systemImage: "exclamationmark.triangle")
                    .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiWarn)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(r.sources) { s in
                Button {
                    if let url = URL(string: s.url) { openURL(url) }
                } label: {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: icon(s.status)).foregroundStyle(tint(s.status))
                            .frame(width: 20)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.source).font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiInk)
                            Text(describe(s)).font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "arrow.up.right").font(.footnote).foregroundStyle(Color.lokiMuted)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the source")
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lokiSurface(rim: v.tint)
    }

    private struct Verdict { let title: String; let note: String; let symbol: String; let tint: Color }

    private func verdict(_ r: Zelda.Verification) -> Verdict {
        let checked = r.sources.filter { $0.status == "found" || $0.status == "not_found" }.count
        switch (r.kind, r.confirmed) {
        case ("unknown", _):
            return Verdict(title: "Not a citation Zelda knows",
                           note: "Zelda checks court cases (like 347 U.S. 483), the U.S. Code (18 U.S.C. § 2703) and federal regulations (40 C.F.R. § 1500.1). Check the format.",
                           symbol: "questionmark.circle", tint: .lokiMuted)
        case (_, 3...):
            return Verdict(title: "Verified by \(r.confirmed) sources",
                           note: "\(r.confirmed) independent public sources have it. It's real; still read it before you cite it.",
                           symbol: "checkmark.seal.fill", tint: .lokiOK)
        case (_, 1...2):
            return Verdict(title: "Found in \(r.confirmed) of \(max(checked, r.confirmed)) sources",
                           note: "Fewer than three sources could confirm it. Many lower-court cases, and anything after 2018, are only in one or two free sources. Open it and check the name, court and year.",
                           symbol: "checkmark.circle", tint: .lokiBrass)
        default:
            if r.denied > 0 {
                return Verdict(title: "Not found",
                               note: "None of the sources have this citation. Check the volume, reporter and page. It may be mistyped, or it may not exist.",
                               symbol: "xmark.octagon", tint: .lokiWarn)
            }
            return Verdict(title: "Couldn't check right now",
                           note: "The sources didn't answer. Try again in a minute.",
                           symbol: "wifi.exclamationmark", tint: .lokiMuted)
        }
    }

    /// The case name or year typed doesn't match what the sources say.
    private func mismatch(_ r: Zelda.Verification) -> String? {
        guard r.kind == "case" else { return nil }
        let typed = text
        let found = r.sources.filter { $0.status == "found" }
        if let year = CiteFormat.year(in: typed),
           let real = found.map(\.year).first(where: { $0.count == 4 }), real != year {
            return "You wrote \(year), but the sources say \(real)."
        }
        if let party = CiteFormat.firstParty(in: typed),
           let name = found.map(\.name).first(where: { !$0.isEmpty }),
           !name.lowercased().contains(party.lowercased()) {
            return "The sources call this case \(name). Check the name you wrote."
        }
        return nil
    }

    private func icon(_ s: String) -> String {
        switch s {
        case "found": "checkmark.circle.fill"
        case "not_found": "xmark.circle"
        case "not_covered": "minus.circle"
        default: "questionmark.circle"
        }
    }

    private func tint(_ s: String) -> Color {
        switch s {
        case "found": .lokiOK
        case "not_found": .lokiWarn
        default: .lokiMuted
        }
    }

    private func describe(_ s: Zelda.Verification.Source) -> String {
        switch s.status {
        case "found":
            return [s.name, s.year].filter { !$0.isEmpty }.joined(separator: " · ").ifEmpty("Found")
        case "not_found": return "Not found here"
        case "not_covered": return "Doesn't cover this kind of citation"
        default: return "Didn't answer. Tap to look yourself."
        }
    }

    // MARK: Actions

    private func take(_ scanned: String) {
        guard !scanned.isEmpty else { return }
        let ns = scanned as NSString
        var found: [String] = []
        for re in WritingReport.citationPatterns {
            for m in re.matches(in: scanned, range: NSRange(location: 0, length: ns.length)) {
                let c = ns.substring(with: m.range).trimmingCharacters(in: .whitespaces)
                if !found.contains(c) { found.append(c) }
            }
        }
        if found.count == 1 {
            text = found[0]
            check()
        } else if found.count > 1 {
            choices = Array(found.prefix(12))
        } else {
            // Nothing in the usual form: put the text in the box to fix by hand.
            text = String(scanned.prefix(300))
            focused = true
        }
    }

    private func check() {
        let c = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard c.count >= 5 else { return }
        focused = false
        working = true
        error = nil
        result = nil
        format = CiteFormat.check(c)
        guard !privateMode else { working = false; return }
        Task {
            do {
                result = try await Zelda.verify(c)
            } catch {
                self.error = (error as? ZeldaError)?.message ?? Friendly.message(error)
            }
            working = false
        }
    }
}

private extension String {
    func ifEmpty(_ other: String) -> String { isEmpty ? other : self }
}

// MARK: Format

/// Common Bluebook forms, checked on this iPhone. Not AI.
enum CiteFormat {
    struct Report {
        let original: String
        let suggested: String
        let notes: [String]
    }

    /// Wrong form, right form, and what to say about it.
    private static let fixes: [(pattern: String, right: String, note: String)] = [
        (#"\b(\d+)\s+U\.?\s?S\.?\s+(?=\d)"#, "$1 U.S. ", "U.S. Reports is written \"U.S.\" with periods."),
        (#"\bS\.?\s?Ct\.?(?=\s+\d)"#, "S. Ct.", "The Supreme Court Reporter is \"S. Ct.\" with a space."),
        (#"\bL\.?\s?Ed\.?\s?2d\b"#, "L. Ed. 2d", "Lawyers' Edition is \"L. Ed. 2d\"."),
        (#"\bF\.?\s?(2|3)(?:d|rd|nd)\b"#, "F.$1d", "Federal Reporter is \"F.2d\" or \"F.3d\", no space."),
        (#"\bF\.?\s?4th\b"#, "F.4th", "Federal Reporter, Fourth Series is \"F.4th\"."),
        (#"\bF\.?\s?Supp\.?\s?(2|3)d\b"#, "F. Supp. $1d", "Federal Supplement is \"F. Supp. 2d\" or \"F. Supp. 3d\", with spaces."),
        (#"\bU\.?\s?S\.?\s?C\.?(?:A\.?)?(?=\s*(?:§|\d|sec))"#, "U.S.C.", "The U.S. Code is \"U.S.C.\" with periods."),
        (#"\bC\.?\s?F\.?\s?R\.?(?=\s*(?:§|\d|pt|part))"#, "C.F.R.", "Federal regulations are \"C.F.R.\" with periods."),
        (#"(U\.S\.C\.|C\.F\.R\.)\s*(?:sec(?:tion)?\.?\s*)?(?=\d)"#, "$1 § ", "Use the section sign: \"§ 2703\"."),
        (#"§(?=\d)"#, "§ ", "Put a space after the section sign."),
        (#"\s+vs?\.?\s+"#, " v. ", "Case names use \"v.\" with a period."),
    ]

    static func check(_ raw: String) -> Report {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        var notes: [String] = []
        for f in fixes {
            guard let re = try? NSRegularExpression(pattern: f.pattern, options: [.caseInsensitive]) else { continue }
            let range = NSRange(s.startIndex..., in: s)
            let fixed = re.stringByReplacingMatches(in: s, range: range, withTemplate: f.right)
            if fixed != s {
                s = fixed
                if !notes.contains(f.note) { notes.append(f.note) }
            }
        }
        s = s.replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
        // Cases need a year in parentheses at the end, like (1954).
        let isCode = s.contains("U.S.C.") || s.contains("C.F.R.")
        if !isCode, s.range(of: #"\d+\s+[A-Za-z]"#, options: .regularExpression) != nil, year(in: s) == nil {
            notes.append("A case citation ends with the year in parentheses, like (1954). Lower courts also name the court: (9th Cir. 2010).")
        }
        return Report(original: raw.trimmingCharacters(in: .whitespacesAndNewlines), suggested: s, notes: notes)
    }

    /// The year in the closing parentheses, if any.
    static func year(in s: String) -> String? {
        guard let r = s.range(of: #"\([^)]*?(\d{4})\)"#, options: .regularExpression) else { return nil }
        let inside = String(s[r])
        return inside.range(of: #"\d{4}"#, options: .regularExpression).map { String(inside[$0]) }
    }

    /// The first party's main word ("Brown" in "Brown v. Board of Education").
    static func firstParty(in s: String) -> String? {
        guard let v = s.range(of: " v. ") else { return nil }
        let words = s[..<v.lowerBound].split(separator: " ").filter { $0.count > 2 && $0.first?.isUppercase == true }
        return words.last.map(String.init)
    }
}

// MARK: Camera

/// Full-screen live text scanner. Tap a line to use it, or use everything in view.
private struct CiteScannerScreen: View {
    let done: (String) -> Void
    @State private var all = ""

    var body: some View {
        ZStack(alignment: .bottom) {
            if DataScannerViewController.isAvailable {
                CiteScanner(onTap: done, onUpdate: { all = $0 })
                    .ignoresSafeArea()
            } else {
                Color.black.ignoresSafeArea()
                Text("The camera isn't available. Allow camera access for LOKI in Settings, then try again.")
                    .font(LokiFont.ui(15)).foregroundStyle(.white).multilineTextAlignment(.center).padding(30)
                    .frame(maxHeight: .infinity)
            }
            VStack(spacing: 10) {
                Text("Point at the citation and tap it. Or use everything in view.")
                    .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(.black.opacity(0.55), in: Capsule())
                HStack(spacing: 12) {
                    Button { done("") } label: {
                        Text("Cancel").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 40)
                    }
                    .buttonStyle(.glass)
                    Button { done(all) } label: {
                        Text("Use what's in view").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 40)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(Color.lokiAccent)
                    .disabled(all.isEmpty)
                }
            }
            .padding(20)
        }
    }
}

private struct CiteScanner: UIViewControllerRepresentable {
    let onTap: (String) -> Void
    let onUpdate: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let vc = DataScannerViewController(recognizedDataTypes: [.text()], qualityLevel: .accurate,
                                           recognizesMultipleItems: true, isHighFrameRateTrackingEnabled: false,
                                           isHighlightingEnabled: true)
        vc.delegate = context.coordinator
        try? vc.startScanning()
        return vc
    }

    func updateUIViewController(_ vc: DataScannerViewController, context: Context) {}

    static func dismantleUIViewController(_ vc: DataScannerViewController, coordinator: Coordinator) {
        vc.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(onTap: onTap, onUpdate: onUpdate) }

    @MainActor final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onTap: (String) -> Void
        let onUpdate: (String) -> Void
        init(onTap: @escaping (String) -> Void, onUpdate: @escaping (String) -> Void) {
            self.onTap = onTap
            self.onUpdate = onUpdate
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) {
            if case .text(let t) = item { onTap(t.transcript) }
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            report(allItems)
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didUpdate updatedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            report(allItems)
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didRemove removedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            report(allItems)
        }

        private func report(_ items: [RecognizedItem]) {
            let text = items.compactMap { item -> String? in
                if case .text(let t) = item { return t.transcript }
                return nil
            }.joined(separator: "\n")
            onUpdate(text)
        }
    }
}
