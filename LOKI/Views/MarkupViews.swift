import SwiftUI
import UIKit
import QuickLook

// MARK: On the post page

/// Private markups: reviewers tap sentences and leave notes; only the author sees them.
struct MarkupSection: View {
    let post: Post
    @State private var store: MarkupStore
    @State private var marking = false
    @State private var reviewing = false

    init(post: Post) {
        self.post = post
        _store = State(initialValue: MarkupStore(postID: post.id, isAuthor: post.isMine))
    }

    var body: some View {
        Card {
            if post.isMine {
                SectionLabel(text: "Markups · \(store.open.count) new")
                Text("Readers can tap any sentence and leave you a private note or a better way to say it. Only you see them, and reviewers stay anonymous.")
                    .font(LokiFont.ui(14))
                    .foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Button { reviewing = true } label: {
                    Label(store.markups.isEmpty ? "No markups yet" : "Open the marked-up copy", systemImage: "doc.text.magnifyingglass")
                        .font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glassProminent)
                .tint(Color.lokiAccent)
                .disabled(store.markups.isEmpty)
            } else {
                SectionLabel(text: "Mark it up")
                Text("Spot a weak line, or have a better one? Tap any sentence to leave the author a private note or a suggested rewrite, or send one overall note. Only the author sees it, and you stay anonymous.")
                    .font(LokiFont.ui(14))
                    .foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Button { marking = true } label: {
                    Label("Mark up this \(post.kind.label.lowercased())", systemImage: "pencil.and.list.clipboard")
                        .font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glassProminent)
                .tint(Color.lokiAccent)
                if !store.markups.isEmpty {
                    let accepted = store.markups.filter { $0.status == "accepted" }.count
                    Text("You've left \(store.markups.count) markup\(store.markups.count == 1 ? "" : "s")\(accepted > 0 ? ", \(accepted) used by the author" : "").")
                        .font(LokiFont.ui(13, relativeTo: .footnote))
                        .foregroundStyle(Color.lokiMuted)
                }
            }
        }
        .task { await store.load() }
        .sheet(isPresented: $marking, onDismiss: { Task { await store.load() } }) {
            MarkupDocumentView(post: post, store: store)
        }
        .sheet(isPresented: $reviewing, onDismiss: { Task { await store.load() } }) {
            AuthorMarkupsView(post: post, store: store)
        }
    }
}

// MARK: Reviewer: tap a sentence, leave a note

struct MarkupDocumentView: View {
    let post: Post
    let store: MarkupStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage("loki.markupNoticeSeen") private var noticeSeen = false

    @State private var selected: Int?       // sentence index; -1 = overall note
    @State private var note = ""
    @State private var suggest = false
    @State private var suggestion = ""
    @State private var busy = false
    @State private var error: String?
    @State private var blocked: Theodore.ScreenNote?

    private var pieces: [Sentences.Piece] { Sentences.split(post.body) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(post.title)
                        .font(LokiFont.serifBold(22, relativeTo: .title2))
                        .foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                    if !noticeSeen { notice }
                    Text("Tap a sentence to mark it up.")
                        .font(LokiFont.ui(13, relativeTo: .footnote))
                        .foregroundStyle(Color.lokiMuted)

                    overall

                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(pieces) { piece in
                            sentence(piece)
                        }
                    }
                    .padding(14)
                    .background(Color.lokiSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.lokiLine, lineWidth: 1))

                    PersuasionNote()
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .backToTop()
            .background(Color.lokiBackground.ignoresSafeArea())
            .keyboardDoneButton()
            .navigationTitle("Mark up")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .tint(Color.lokiAccent)
    }

    private var notice: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Before your first markup", systemImage: "hand.wave")
                .font(LokiFont.uiBold(15)).foregroundStyle(Color.lokiInk)
            Text("Markups are private to the author, and you stay anonymous. Say it straight; swearing is fine. An AI check on your iPhone stops only the extremes: threats, slurs, sexual harassment, someone's private details, and client confidences. We're still tuning where that line sits, so tell us through Contact if it gets one wrong.")
                .font(LokiFont.ui(14)).foregroundStyle(Color.lokiInk)
                .fixedSize(horizontal: false, vertical: true)
            Button("Got it") { noticeSeen = true }.font(LokiFont.uiBold(14))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.lokiBrass.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    @ViewBuilder
    private var overall: some View {
        let mine = store.markups.filter(\.isOverall)
        VStack(alignment: .leading, spacing: 8) {
            Button {
                select(-1, text: nil)
            } label: {
                Label("Leave an overall note", systemImage: "text.bubble")
                    .font(LokiFont.uiBold(15))
            }
            ForEach(mine) { m in myMarkup(m) }
            if selected == -1 { composer(anchor: nil, index: nil) }
        }
    }

    private func sentence(_ piece: Sentences.Piece) -> some View {
        let mine = store.markups.filter { $0.anchorText == piece.text }
        let isSelected = selected == piece.id
        return VStack(alignment: .leading, spacing: 6) {
            Button {
                select(piece.id, text: piece.text)
            } label: {
                Text(piece.text)
                    .font(LokiFont.serif(17))
                    .foregroundStyle(Color.lokiInk)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 5)
                    .padding(.horizontal, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(isSelected ? Color.lokiAccent.opacity(0.14) : (mine.isEmpty ? Color.clear : Color.lokiBrass.opacity(0.12)),
                                in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Mark up this sentence")
            ForEach(mine) { m in myMarkup(m).padding(.leading, 12) }
            if isSelected { composer(anchor: piece.text, index: piece.id).padding(.leading, 12) }
        }
        .padding(.bottom, piece.endsParagraph ? 12 : 0)
    }

    private func myMarkup(_ m: Markup) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Rectangle().fill(Color.lokiBrass).frame(width: 3).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                if !m.note.isEmpty {
                    Text(m.note).font(LokiFont.serif(15)).foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let s = m.suggestion {
                    Text("Suggested: \(s)").font(LokiFont.serif(15)).foregroundStyle(Color.lokiOK)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    Text(m.status == "accepted" ? "Used by the author" : m.status == "dismissed" ? "Seen by the author" : "Sent privately")
                        .font(LokiFont.ui(12, relativeTo: .caption))
                        .foregroundStyle(m.status == "accepted" ? Color.lokiOK : Color.lokiMuted)
                    Spacer()
                    if m.isOpen {
                        Button("Delete", role: .destructive) {
                            Task { try? await store.delete(m.id) }
                        }
                        .font(LokiFont.ui(12, relativeTo: .caption))
                    }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func composer(anchor: String?, index: Int?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            LokiField(label: anchor == nil ? "Your overall note" : "Your note", text: $note,
                      prompt: anchor == nil ? "The big picture: what works, what doesn't" : "What's wrong, or what would make it stronger?",
                      axis: .vertical, lines: 2...8)
            if let anchor {
                Toggle(isOn: $suggest) {
                    Text("Suggest a rewrite of this sentence").font(LokiFont.ui(14)).foregroundStyle(Color.lokiInk)
                }
                .onChange(of: suggest) { _, on in if on && suggestion.isEmpty { suggestion = anchor } }
                if suggest {
                    LokiField(label: "Your version", text: $suggestion, prompt: "", axis: .vertical, lines: 2...6)
                    if suggestion != anchor && !suggestion.isEmpty {
                        ChangesView(old: anchor, new: suggestion)
                    }
                }
            }
            if let blocked {
                VStack(alignment: .leading, spacing: 6) {
                    Label("This can't be sent as written", systemImage: "hand.raised")
                        .font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiInk)
                    Text("It may cross the “\(blocked.rule)” line. \(blocked.fix) Edit it and send again.")
                        .font(LokiFont.ui(14)).foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .background(Color.lokiWarn.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            ErrorLine(text: error)
            HStack(spacing: 10) {
                Button("Cancel") { selected = nil }.font(LokiFont.ui(15))
                Spacer()
                PrimaryButton(title: "Send privately", busy: busy) { send(anchor: anchor, index: index) }
                    .frame(maxWidth: 200)
                    .disabled(note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                              && !(suggest && !suggestion.isEmpty && suggestion != anchor))
            }
        }
        .padding(12)
        .background(Color.lokiBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.lokiAccent.opacity(0.4), lineWidth: 1))
    }

    private func select(_ id: Int, text: String?) {
        withAnimation(.smooth(duration: 0.25)) {
            selected = (selected == id) ? nil : id
            note = ""
            suggest = false
            suggestion = ""
            error = nil
            blocked = nil
        }
    }

    private func send(anchor: String?, index: Int?) {
        busy = true
        error = nil
        blocked = nil
        let s = suggest ? suggestion : nil
        Task {
            defer { busy = false }
            // Required for markups: the open-standard check on this iPhone.
            if let found = await Theodore.screenMarkup([note, s ?? ""].joined(separator: "\n")) {
                blocked = found
                return
            }
            do {
                try await store.add(anchor: anchor, index: index, note: note, suggestion: s)
                noticeSeen = true
                withAnimation { selected = nil }
                note = ""
                suggestion = ""
                suggest = false
            } catch {
                self.error = Friendly.message(error)
            }
        }
    }
}

// MARK: Author: the marked-up copy

struct AuthorMarkupsView: View {
    let post: Post
    let store: MarkupStore
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss

    @State private var showResolved = false
    @State private var previewURL: URL?
    @State private var error: String?
    @State private var confirmBlock: Markup?

    private var visible: [Markup] { store.markups.filter { showResolved || $0.isOpen } }
    private var current: Post { library.post(post.id) ?? post }
    private var pieces: [Sentences.Piece] { Sentences.split(current.body) }
    private var stale: [Markup] {
        visible.filter { m in !m.isOverall && !pieces.contains { $0.text == m.anchorText } }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(current.title)
                        .font(LokiFont.serifBold(22, relativeTo: .title2))
                        .foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(store.open.count) new · reviewers are anonymous. Block one and you'll never hear from them again, without learning who they are.")
                        .font(LokiFont.ui(13, relativeTo: .footnote))
                        .foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                    Toggle("Show resolved", isOn: $showResolved).font(LokiFont.ui(14))
                    ErrorLine(text: error ?? store.error)

                    let overall = visible.filter(\.isOverall)
                    if !overall.isEmpty {
                        SectionLabel(text: "Overall notes")
                        ForEach(overall) { m in card(m, sentence: nil) }
                    }

                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(pieces) { piece in
                            let here = visible.filter { $0.anchorText == piece.text }
                            VStack(alignment: .leading, spacing: 8) {
                                Text(piece.text)
                                    .font(LokiFont.serif(17))
                                    .foregroundStyle(Color.lokiInk)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .padding(.vertical, 4)
                                    .padding(.horizontal, 6)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(here.isEmpty ? Color.clear : Color.lokiBrass.opacity(0.14),
                                                in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                                ForEach(here) { m in card(m, sentence: piece.text).padding(.leading, 12) }
                            }
                            .padding(.bottom, piece.endsParagraph ? 12 : 2)
                        }
                    }
                    .padding(14)
                    .background(Color.lokiSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.lokiLine, lineWidth: 1))

                    if !stale.isEmpty {
                        SectionLabel(text: "On sentences you've since changed")
                        ForEach(stale) { m in card(m, sentence: m.anchorText) }
                    }
                }
                .padding(20)
            }
            .backToTop()
            .background(Color.lokiBackground.ignoresSafeArea())
            .navigationTitle("Markups")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .topBarLeading) {
                    // Opens the PDF; its share button saves it to Files or sends it anywhere.
                    Button { previewURL = makePDF() } label: { Label("PDF", systemImage: "doc.richtext") }
                        .accessibilityLabel("View, save or share as PDF")
                }
            }
            .quickLookPreview($previewURL)
            .confirmationDialog("Block \(confirmBlock?.reviewer ?? "this reviewer")?",
                                isPresented: Binding(get: { confirmBlock != nil }, set: { if !$0 { confirmBlock = nil } }),
                                titleVisibility: .visible) {
                Button("Block", role: .destructive) {
                    if let m = confirmBlock {
                        Task { do { try await store.blockReviewer(m.id) } catch { self.error = Friendly.message(error) } }
                    }
                    confirmBlock = nil
                }
                Button("Cancel", role: .cancel) { confirmBlock = nil }
            } message: {
                Text("Their markups disappear and new ones won't reach you. They aren't told, and you won't learn who they are.")
            }
        }
        .tint(Color.lokiAccent)
    }

    private func card(_ m: Markup, sentence: String?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(m.reviewer ?? "Reviewer").font(LokiFont.uiBold(13)).foregroundStyle(Color.lokiInk)
                Text(m.createdAt.formatted(date: .abbreviated, time: .omitted))
                    .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                Spacer()
                if !m.isOpen {
                    Text(m.status == "accepted" ? "Accepted" : "Resolved")
                        .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                }
                Menu {
                    Button(role: .destructive) { confirmBlock = m } label: { Label("Block this reviewer", systemImage: "nosign") }
                } label: {
                    Image(systemName: "ellipsis").foregroundStyle(Color.lokiMuted).frame(width: 36, height: 28)
                }
                .accessibilityLabel("More options")
            }
            if !m.note.isEmpty {
                Text(m.note).font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            if let s = m.suggestion, let sentence {
                ChangesView(old: sentence, new: s)
            }
            if m.isOpen {
                HStack(spacing: 10) {
                    if m.suggestion != nil && sentence != nil && pieces.contains(where: { $0.text == sentence }) {
                        Button { act { try await store.accept(m.id); await library.refresh() } } label: {
                            Label("Use it", systemImage: "checkmark").font(LokiFont.uiBold(14)).frame(maxWidth: .infinity, minHeight: 30)
                        }
                        .buttonStyle(.glassProminent).tint(Color.lokiOK)
                    }
                    Button { act { try await store.dismiss(m.id) } } label: {
                        Label("Resolve", systemImage: "checkmark.circle").font(LokiFont.uiBold(14)).frame(maxWidth: .infinity, minHeight: 30)
                    }
                    .buttonStyle(.glass)
                }
            }
        }
        .padding(12)
        .background(Color.lokiBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.lokiBrass.opacity(0.5), lineWidth: 1))
    }

    private func act(_ work: @escaping () async throws -> Void) {
        error = nil
        Task {
            do { try await work() } catch { self.error = Friendly.message(error) }
        }
    }

    private func makePDF() -> URL? {
        MarkupPDF.make(post: current, markups: store.markups)
    }
}

// MARK: PDF

enum MarkupPDF {
    /// A printable copy of the post with every markup under its sentence. Made on the iPhone.
    static func make(post: Post, markups: [Markup]) -> URL? {
        func font(_ name: String, _ size: CGFloat) -> UIFont { UIFont(name: name, size: size) ?? .systemFont(ofSize: size) }
        let ink = UIColor(hex: 0x2A251F), muted = UIColor(hex: 0x6C6150), brass = UIColor(hex: 0x8E6F2C), ok = UIColor(hex: 0x4B6A3A)
        let body = NSMutableParagraphStyle(); body.paragraphSpacing = 4; body.lineSpacing = 2
        let indent = NSMutableParagraphStyle(); indent.firstLineHeadIndent = 18; indent.headIndent = 18; indent.paragraphSpacing = 6

        let doc = NSMutableAttributedString()
        func add(_ s: String, _ f: UIFont, _ c: UIColor, _ p: NSParagraphStyle = body) {
            doc.append(NSAttributedString(string: s + "\n", attributes: [.font: f, .foregroundColor: c, .paragraphStyle: p]))
        }
        add("LOKI · Marked-up copy", font("LibreFranklin-SemiBold", 9), muted)
        add(post.title, font("LibreCaslonText-SemiBold", 18), ink)
        add("\(post.kind.label) · version \(post.version) · \(Date().formatted(date: .long, time: .omitted))", font("LibreFranklin-Regular", 9), muted)
        add("", font("LibreFranklin-Regular", 6), ink)
        add((post.kind == .bill ? "One subject: " : "Thesis: ") + post.thesis, font("LibreCaslonText-Regular", 12), ink)
        add("", font("LibreFranklin-Regular", 6), ink)

        func addMarkup(_ m: Markup) {
            var line = "\(m.reviewer ?? "Reviewer")"
            if m.status != "open" { line += m.status == "accepted" ? " (accepted)" : " (resolved)" }
            add(line, font("LibreFranklin-SemiBold", 9), brass, indent)
            if !m.note.isEmpty { add(m.note, font("LibreCaslonText-Regular", 10.5), ink, indent) }
            if let s = m.suggestion { add("Suggested: " + s, font("LibreCaslonText-Regular", 10.5), ok, indent) }
        }

        let overall = markups.filter(\.isOverall)
        if !overall.isEmpty {
            add("Overall notes", font("LibreFranklin-SemiBold", 11), ink)
            overall.forEach(addMarkup)
            add("", font("LibreFranklin-Regular", 6), ink)
        }
        for piece in Sentences.split(post.body) {
            add(piece.text, font("LibreCaslonText-Regular", 12), ink)
            markups.filter { $0.anchorText == piece.text }.forEach(addMarkup)
            if piece.endsParagraph { add("", font("LibreFranklin-Regular", 4), ink) }
        }
        add("", font("LibreFranklin-Regular", 8), ink)
        add("Reviewers are anonymous. Arguments on LOKI are meant to persuade; they aren't legal advice.", font("LibreFranklin-Regular", 8), muted)

        let page = CGRect(x: 0, y: 0, width: 612, height: 792)       // US Letter
        let renderer = UIPrintPageRenderer()
        renderer.addPrintFormatter(UISimpleTextPrintFormatter(attributedText: doc), startingAtPageAt: 0)
        renderer.setValue(page, forKey: "paperRect")
        renderer.setValue(page.insetBy(dx: 60, dy: 60), forKey: "printableRect")
        let data = NSMutableData()
        UIGraphicsBeginPDFContextToData(data, page, [kCGPDFContextTitle as String: post.title, kCGPDFContextCreator as String: "LOKI"])
        for i in 0..<renderer.numberOfPages {
            UIGraphicsBeginPDFPage()
            renderer.drawPage(at: i, in: UIGraphicsGetPDFContextBounds())
        }
        UIGraphicsEndPDFContext()

        let safe = post.title.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(separator: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("LOKI-markups-\(safe.prefix(40)).pdf")
        do { try data.write(to: url); return url } catch { return nil }
    }
}
