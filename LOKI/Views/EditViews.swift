import SwiftUI

// MARK: Word-by-word changes

enum Diff {
    /// Splits text into words and the spaces between them, so spacing survives.
    static func tokens(_ s: String) -> [String] {
        var out: [String] = []
        var i = s.startIndex
        while i < s.endIndex {
            let isSpace = s[i].isWhitespace
            var j = s.index(after: i)
            while j < s.endIndex && s[j].isWhitespace == isSpace { j = s.index(after: j) }
            out.append(String(s[i..<j]))
            i = j
        }
        return out
    }

    /// The new text with additions underlined in green and removals struck through in red.
    static func marked(old: String, new: String) -> (text: AttributedString, changes: Int) {
        let a = tokens(old), b = tokens(new)
        var removed = Set<Int>(), inserted = Set<Int>()
        for change in b.difference(from: a) {
            switch change {
            case .remove(let offset, _, _): removed.insert(offset)
            case .insert(let offset, _, _): inserted.insert(offset)
            }
        }
        var out = AttributedString()
        var i = 0, j = 0
        while i < a.count || j < b.count {
            if i < a.count, removed.contains(i) {
                var t = AttributedString(a[i])
                t.strikethroughStyle = Text.LineStyle.single
                t.foregroundColor = .lokiWarn
                t.backgroundColor = Color.lokiWarn.opacity(0.12)
                out += t
                i += 1
            } else if j < b.count, inserted.contains(j) {
                var t = AttributedString(b[j])
                t.underlineStyle = Text.LineStyle.single
                t.foregroundColor = .lokiOK
                t.backgroundColor = Color.lokiOK.opacity(0.14)
                out += t
                j += 1
            } else if i < a.count, j < b.count {
                out += AttributedString(b[j])
                i += 1
                j += 1
            } else {
                break
            }
        }
        let changedWords = removed.filter { !a[$0].allSatisfy(\.isWhitespace) }.count
            + inserted.filter { !b[$0].allSatisfy(\.isWhitespace) }.count
        return (out, changedWords)
    }
}

/// Shows changes, or the full proposed text.
struct ChangesView: View {
    let old: String
    let new: String
    @State private var showFull = false

    var body: some View {
        let marked = Diff.marked(old: old, new: new)
        VStack(alignment: .leading, spacing: 10) {
            Picker("Show", selection: $showFull) {
                Text("Changes").tag(false)
                Text("Full text").tag(true)
            }
            .pickerStyle(.segmented)
            if !showFull {
                HStack(spacing: 14) {
                    Label("Added", systemImage: "plus").foregroundStyle(Color.lokiOK)
                    Label("Removed", systemImage: "minus").foregroundStyle(Color.lokiWarn)
                    Spacer()
                    Text("\(marked.changes) word\(marked.changes == 1 ? "" : "s") changed").foregroundStyle(Color.lokiMuted)
                }
                .font(LokiFont.ui(12, relativeTo: .caption))
            }
            Text(showFull ? AttributedString(new) : marked.text)
                .font(LokiFont.serif(16))
                .foregroundStyle(Color.lokiInk)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
    }
}

// MARK: Rows

struct EditRow: View {
    let edit: ProposedEdit

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(edit.displayName).font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiInk)
                    Text(edit.createdAt.formatted(date: .abbreviated, time: .omitted))
                        .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                    Spacer(minLength: 4)
                    if !edit.isOpen {
                        Text(edit.statusLabel)
                            .font(LokiFont.uiBold(12, relativeTo: .caption))
                            .foregroundStyle(edit.status == "accepted" ? Color.lokiOK : Color.lokiMuted)
                    }
                }
                Text(edit.note.isEmpty ? "No note" : edit.note)
                    .font(LokiFont.serif(15, relativeTo: .subheadline))
                    .foregroundStyle(edit.note.isEmpty ? Color.lokiMuted : Color.lokiInk)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 10) {
                    if edit.aiAssisted { Badge(label: "AI-assisted", symbol: "✦", tint: .lokiBrass, interactive: false) }
                    Label("\(edit.talkCount)", systemImage: "bubble.left")
                        .font(LokiFont.ui(12, relativeTo: .caption))
                        .foregroundStyle(Color.lokiMuted)
                        .accessibilityLabel("\(edit.talkCount) replies")
                    if edit.isStale {
                        Text("Based on an older version")
                            .font(LokiFont.ui(12, relativeTo: .caption))
                            .foregroundStyle(Color.lokiWarn)
                    }
                    if edit.hidden {
                        Text("Hidden").font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiWarn)
                    }
                }
            }
            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Color.lokiMuted)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }
}

// MARK: One proposed edit, with its talk

struct EditThreadView: View {
    let editID: UUID
    let thread: PostThread
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss

    @State private var busy = false
    @State private var error: String?
    @State private var confirmAccept = false

    private var edit: ProposedEdit? { thread.edits.first { $0.id == editID } }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let edit {
                    content(edit)
                        .padding(20)
                } else {
                    ContentUnavailableView("This edit isn't available", systemImage: "doc.questionmark")
                        .padding(.top, 60)
                }
            }
            .background(Color.lokiBackground.ignoresSafeArea())
            .scrollDismissesKeyboard(.interactively)
            .keyboardDoneButton()
            .navigationTitle("Proposed edit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                if let edit, !edit.isMine {
                    ToolbarItem(placement: .topBarLeading) {
                        ContentMenu(target: .edit(edit.id), isMine: false, alreadyFlagged: edit.myFlagged,
                                    onBlocked: { dismiss() })
                    }
                }
            }
        }
        .tint(Color.lokiAccent)
    }

    private func content(_ edit: ProposedEdit) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text("To “\(edit.postTitle)”")
                    .font(LokiFont.serifBold(20, relativeTo: .title3))
                    .foregroundStyle(Color.lokiInk)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Proposed by \(edit.displayName) · \(edit.createdAt.formatted(date: .abbreviated, time: .omitted)) · \(edit.statusLabel)")
                    .font(LokiFont.ui(13, relativeTo: .footnote))
                    .foregroundStyle(Color.lokiMuted)
                if edit.aiAssisted {
                    Badge(label: "AI-assisted", symbol: "✦", tint: .lokiBrass)
                }
            }

            if edit.hidden { HiddenNotice(noun: "proposed edit", note: edit.modNote) }

            if !edit.note.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    SectionLabel(text: "Why")
                    Text(edit.note)
                        .font(LokiFont.serifItalic(17))
                        .foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if edit.isStale {
                Text("This was proposed on version \(edit.baseVersion). The post is now version \(edit.postVersion), so accepting it replaces any changes made since.")
                    .font(LokiFont.ui(13, relativeTo: .footnote))
                    .foregroundStyle(Color.lokiWarn)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Card {
                SectionLabel(text: edit.isOpen ? "What would change" : "What it changed")
                ChangesView(old: edit.postBody, new: edit.body)
            }

            if edit.isOpen { actions(edit) }
            ErrorLine(text: error)

            VStack(alignment: .leading, spacing: 8) {
                SectionLabel(text: "Talk · \(thread.talk(for: edit.id).count)")
                ForEach(thread.talk(for: edit.id)) { c in
                    CommentRow(comment: c, onDelete: c.isMine ? { remove(c.id) } : nil)
                    Divider().overlay(Color.lokiLine)
                }
                if thread.talk(for: edit.id).isEmpty {
                    Text("Talk it over in public before it's accepted or declined.")
                        .font(LokiFont.ui(14))
                        .foregroundStyle(Color.lokiMuted)
                }
                Composer(label: "Reply", prompt: "Agree, disagree, or suggest a tweak", buttonTitle: "Post reply") { text, ai in
                    try await thread.addComment(text, edit: edit.id, ai: ai)
                }
            }
        }
    }

    @ViewBuilder
    private func actions(_ edit: ProposedEdit) -> some View {
        if edit.onMyPost {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Button { confirmAccept = true } label: {
                        Label("Accept", systemImage: "checkmark").font(LokiFont.uiBold(16)).frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(Color.lokiOK)
                    Button { run { try await thread.decline(edit.id) } } label: {
                        Label("Decline", systemImage: "xmark").font(LokiFont.uiBold(16)).frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.glass)
                }
                .disabled(busy)
                if edit.aiAssisted {
                    Text("This edit is AI-assisted. Accepting it labels your post AI-assisted too.")
                        .font(LokiFont.ui(12, relativeTo: .caption))
                        .foregroundStyle(Color.lokiMuted)
                }
            }
            .confirmationDialog("Accept this edit?", isPresented: $confirmAccept, titleVisibility: .visible) {
                Button("Accept and update my post") {
                    run {
                        try await thread.accept(edit.id)
                        await library.refresh()
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your post's text is replaced with this version. The old version stays in the history.")
            }
        } else if edit.isMine {
            Button { run { try await thread.withdraw(edit.id) } } label: {
                Text("Withdraw my edit").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.glass)
            .disabled(busy)
        }
    }

    private func remove(_ id: UUID) {
        run { try await thread.deleteComment(id) }
    }

    private func run(_ work: @escaping () async throws -> Void) {
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do { try await work() } catch { self.error = Friendly.message(error) }
        }
    }
}

// MARK: Propose an edit

struct ProposeEditView: View {
    let post: Post
    let thread: PostThread
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model

    @State private var screenNote: Theodore.ScreenNote?
    @State private var text: String
    @State private var note = ""
    @State private var ai = false
    @State private var busy = false
    @State private var error: String?

    init(post: Post, thread: PostThread) {
        self.post = post
        self.thread = thread
        _text = State(initialValue: post.body)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Change the text directly. The author decides whether to accept it, and anyone can talk it over first.")
                        .font(LokiFont.serif(16))
                        .foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                    LokiField(label: post.kind == .bill ? "Bill text" : "Argument", text: $text, prompt: "", axis: .vertical)
                        .lineLimit(8...40)
                    LokiField(label: "What did you change, and why?", text: $note,
                              prompt: "e.g. Added the Carpenter holding and tightened the second paragraph", axis: .vertical)
                        .lineLimit(2...5)
                    Toggle(isOn: $ai) {
                        Text("✦ AI helped write this edit").font(LokiFont.ui(14)).foregroundStyle(Color.lokiInk)
                    }
                    Text("If an AI-assisted edit is accepted, the post is labeled AI-assisted.")
                        .font(LokiFont.ui(12, relativeTo: .caption))
                        .foregroundStyle(Color.lokiMuted)
                    if text != post.body {
                        Card {
                            SectionLabel(text: "Your changes")
                            ChangesView(old: post.body, new: text)
                        }
                    }
                    if let screenNote {
                        ScreenNoteView(note: screenNote,
                                       onEdit: { self.screenNote = nil },
                                       onPostAnyway: { self.screenNote = nil; submit(skipCheck: true) })
                    }
                    ErrorLine(text: error)
                    PrimaryButton(title: "Propose edit", busy: busy) { submit() }
                }
                .padding(20)
            }
            .background(Color.lokiBackground.ignoresSafeArea())
            .scrollDismissesKeyboard(.interactively)
            .keyboardDoneButton()
            .navigationTitle("Propose an edit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .tint(Color.lokiAccent)
    }

    private func submit(skipCheck: Bool = false) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed == post.body.trimmingCharacters(in: .whitespacesAndNewlines) {
            error = "Nothing's changed yet."
            return
        }
        if trimmed.count < 20 {
            error = "That's too short to be the whole \(post.kind.label.lowercased())."
            return
        }
        busy = true
        error = nil
        Task {
            defer { busy = false }
            if !skipCheck && model.settings.aiScreening,
               let found = await Theodore.screen(trimmed + "\n\n" + note) {
                screenNote = found
                return
            }
            do {
                try await thread.proposeEdit(body: trimmed, note: note, ai: ai)
                dismiss()
            } catch {
                self.error = Friendly.message(error)
            }
        }
    }
}

// MARK: One past version

struct VersionSheet: View {
    let entry: HistoryEntry
    let nextBody: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(entry.title)
                        .font(LokiFont.serifBold(22, relativeTo: .title2))
                        .foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Version \(entry.version), replaced \(entry.replacedAt.formatted(date: .abbreviated, time: .shortened)) by \(entry.replacedBy).")
                        .font(LokiFont.ui(13, relativeTo: .footnote))
                        .foregroundStyle(Color.lokiMuted)
                    Text(entry.thesis)
                        .font(LokiFont.serifItalic(17))
                        .foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                    Card {
                        SectionLabel(text: "What changed next")
                        ChangesView(old: entry.body, new: nextBody)
                    }
                }
                .padding(20)
            }
            .background(Color.lokiBackground.ignoresSafeArea())
            .navigationTitle("Version \(entry.version)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .tint(Color.lokiAccent)
    }
}
