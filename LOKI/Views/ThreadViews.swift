import SwiftUI

/// A section that folds away, with a count, so the argument stays in front.
struct Fold<Content: View>: View {
    let title: String
    let count: Int
    let content: Content
    @State private var open: Bool

    init(title: String, count: Int, startOpen: Bool = false, @ViewBuilder content: () -> Content) {
        self.title = title
        self.count = count
        self.content = content()
        _open = State(initialValue: startOpen)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button {
                withAnimation(.smooth(duration: 0.3)) { open.toggle() }
            } label: {
                HStack {
                    Text("\(title.uppercased()) · \(count)")
                        .font(LokiFont.uiBold(13, relativeTo: .footnote))
                        .tracking(1.2)
                        .foregroundStyle(Color.lokiInk)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.lokiMuted)
                        .rotationEffect(.degrees(open ? 0 : -90))
                }
                .frame(minHeight: 32)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(title), \(count)")
            .accessibilityValue(open ? "Expanded" : "Collapsed")

            if open {
                content
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.lokiSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.lokiLine, lineWidth: 1))
    }
}

/// Shown on something hidden by flags or a moderator (only its author and moderators see it).
struct HiddenNotice: View {
    let noun: String
    let note: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "eye.slash").foregroundStyle(Color.lokiWarn).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Hidden from readers")
                    .font(LokiFont.uiBold(14))
                    .foregroundStyle(Color.lokiInk)
                Text(note.isEmpty
                     ? "Readers flagged this \(noun), so only its author and moderators can see it until a moderator reviews it."
                     : "A moderator hid this \(noun). \(note)")
                    .font(LokiFont.ui(13, relativeTo: .footnote))
                    .foregroundStyle(Color.lokiInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.lokiWarn.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// "…" menu: flag or block someone else's writing, or delete your own.
struct ContentMenu: View {
    let target: Target
    let isMine: Bool
    var alreadyFlagged = false
    var onDelete: (() -> Void)? = nil
    var onBlocked: (() -> Void)? = nil

    @Environment(Library.self) private var library
    @State private var flagging = false
    @State private var confirmBlock = false
    @State private var confirmDelete = false

    var body: some View {
        if isMine && onDelete == nil {
            EmptyView()
        } else {
            Menu {
                if isMine {
                    Button(role: .destructive) { confirmDelete = true } label: {
                        Label("Delete", systemImage: "trash")
                    }
                } else {
                    Button { flagging = true } label: {
                        Label(alreadyFlagged ? "You flagged this" : "Flag…", systemImage: "flag")
                    }
                    .disabled(alreadyFlagged)
                    Button(role: .destructive) { confirmBlock = true } label: {
                        Label("Block author", systemImage: "nosign")
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.lokiMuted)
                    .frame(width: 44, height: 32)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("More options")
            .sheet(isPresented: $flagging) {
                FlagSheet(target: target).environment(library)
            }
            .confirmationDialog("Block this person?", isPresented: $confirmBlock, titleVisibility: .visible) {
                Button("Block", role: .destructive) {
                    Task {
                        try? await library.block(authorOf: target)
                        onBlocked?()
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("You won't see their posts, comments or edits. They aren't told. You can unblock them in your profile.")
            }
            .confirmationDialog("Delete this \(target.noun)?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) { onDelete?() }
                Button("Cancel", role: .cancel) {}
            }
        }
    }
}

/// Pick which guideline something breaks.
struct FlagSheet: View {
    let target: Target
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss

    @State private var reason: String?
    @State private var note = ""
    @State private var busy = false
    @State private var error: String?
    @State private var sent = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if sent {
                        Text("Thanks for flagging.")
                            .font(LokiFont.serifBold(22, relativeTo: .title2))
                            .foregroundStyle(Color.lokiInk)
                        Text("Flags are private. At 3 flags, it's hidden until a moderator checks it against the guidelines.")
                            .font(LokiFont.serif(17))
                            .foregroundStyle(Color.lokiInk)
                            .fixedSize(horizontal: false, vertical: true)
                        PrimaryButton(title: "Done") { dismiss() }
                    } else {
                        Text("Which guideline does this \(target.noun) break?")
                            .font(LokiFont.serifBold(22, relativeTo: .title2))
                            .foregroundStyle(Color.lokiInk)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Flag only for the Not allowed list, never because you disagree. Disagreement belongs in the votes.")
                            .font(LokiFont.ui(14))
                            .foregroundStyle(Color.lokiMuted)
                            .fixedSize(horizontal: false, vertical: true)
                        VStack(spacing: 0) {
                            ForEach(FlagReason.all.indices, id: \.self) { i in
                                reasonRow(FlagReason.all[i].name, FlagReason.all[i].detail)
                                if i < FlagReason.all.count - 1 { Divider().overlay(Color.lokiLine) }
                            }
                        }
                        .padding(.horizontal, 14)
                        .background(Color.lokiSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.lokiLine, lineWidth: 1))
                        LokiField(label: "Anything a moderator should know? (optional)", text: $note,
                                  prompt: "Context helps", axis: .vertical)
                            .lineLimit(2...5)
                        ErrorLine(text: error)
                        PrimaryButton(title: "Send flag", busy: busy, action: send)
                            .disabled(reason == nil)
                    }
                }
                .padding(20)
            }
            .background(Color.lokiBackground.ignoresSafeArea())
            .scrollDismissesKeyboard(.interactively)
            .keyboardDoneButton()
            .navigationTitle("Flag")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !sent {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                }
            }
        }
        .tint(Color.lokiAccent)
    }

    private func reasonRow(_ name: String, _ detail: String) -> some View {
        Button { reason = name } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: reason == name ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(reason == name ? Color.lokiAccent : Color.lokiMuted)
                    .font(.title3)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(LokiFont.uiBold(15)).foregroundStyle(Color.lokiInk)
                    Text(detail).font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(reason == name ? .isSelected : [])
    }

    private func send() {
        guard let reason, !busy else { return }
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do {
                try await library.flag(target, reason: reason, note: note)
                sent = true
            } catch {
                self.error = Friendly.message(error)
            }
        }
    }
}

/// One comment, counterargument or talk reply.
struct CommentRow: View {
    let comment: Comment
    var isPick = false
    var pickLabel: String? = nil
    var onPick: (() -> Void)? = nil
    var onDelete: (() -> Void)? = nil
    /// Set for the post's author: tick to let the writer know you saw it.
    var onToggleSeen: ((Bool) -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(comment.displayName)
                    .font(LokiFont.uiBold(14))
                    .foregroundStyle(Color.lokiInk)
                if let role = comment.authorRole, comment.authorName != nil {
                    Text(role)
                        .font(LokiFont.ui(12, relativeTo: .caption))
                        .foregroundStyle(Color.lokiMuted)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Text(comment.createdAt.formatted(date: .abbreviated, time: .omitted))
                    .font(LokiFont.ui(12, relativeTo: .caption))
                    .foregroundStyle(Color.lokiMuted)
                ContentMenu(target: .comment(comment.id), isMine: comment.isMine,
                            alreadyFlagged: comment.myFlagged, onDelete: onDelete)
            }
            if comment.hidden {
                HiddenNotice(noun: "comment", note: comment.modNote)
            }
            Text(comment.body)
                .font(LokiFont.serif(16))
                .foregroundStyle(Color.lokiInk)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            if isPick || comment.aiAssisted || comment.byPostAuthor {
                HStack(spacing: 6) {
                    if isPick { Badge(label: "Author's pick", symbol: "★", tint: .lokiBrass) }
                    if comment.byPostAuthor && !comment.isMine { Badge(label: "Author", tint: .lokiAccent) }
                    if comment.aiAssisted { Badge(label: "AI-assisted", symbol: "✦", tint: .lokiBrass) }
                }
            }
            if let pickLabel, let onPick {
                Button(pickLabel, action: onPick)
                    .font(LokiFont.ui(13, relativeTo: .footnote))
            }
            if let onToggleSeen {
                Button {
                    onToggleSeen(!comment.seenByAuthor)
                } label: {
                    Label(comment.seenByAuthor ? "Seen" : "Mark as seen",
                          systemImage: comment.seenByAuthor ? "checkmark.square.fill" : "square")
                        .font(LokiFont.ui(13, relativeTo: .footnote))
                        .foregroundStyle(comment.seenByAuthor ? Color.lokiOK : Color.lokiMuted)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Lets the writer know you saw it")
            } else if comment.seenByAuthor {
                Label("Seen by the author", systemImage: "checkmark")
                    .font(LokiFont.ui(12, relativeTo: .caption))
                    .foregroundStyle(Color.lokiOK)
            }
        }
        .padding(.vertical, 6)
    }
}

/// A box for writing a comment, counterargument or reply.
struct Composer: View {
    let label: String
    let prompt: String
    let buttonTitle: String
    let send: (String, Bool) async throws -> Void

    @Environment(AppModel.self) private var model
    @State private var text = ""
    @State private var ai = false
    @State private var busy = false
    @State private var error: String?
    @State private var screenNote: Theodore.ScreenNote?

    private var ready: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2 }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LokiField(label: label, text: $text, prompt: prompt, axis: .vertical)
                .lineLimit(2...8)
                .textInputAutocapitalization(.sentences)
            Toggle(isOn: $ai) {
                Text("✦ AI helped write this")
                    .font(LokiFont.ui(14))
                    .foregroundStyle(Color.lokiInk)
            }
            Text("Public. No privileged or confidential client information.")
                .font(LokiFont.ui(12, relativeTo: .caption))
                .foregroundStyle(Color.lokiMuted)
            if let screenNote {
                ScreenNoteView(note: screenNote,
                               onEdit: { self.screenNote = nil },
                               onPostAnyway: { self.screenNote = nil; submit(skipCheck: true) })
            }
            ErrorLine(text: error)
            PrimaryButton(title: buttonTitle, busy: busy) { submit() }
                .disabled(!ready)
        }
        .padding(.top, 4)
    }

    private func submit(skipCheck: Bool = false) {
        guard ready, !busy else { return }
        busy = true
        error = nil
        Task {
            defer { busy = false }
            if !skipCheck && model.settings.aiScreening, let note = await Theodore.screen(text) {
                screenNote = note
                return
            }
            do {
                try await send(text, ai)
                text = ""
                ai = false
                hideKeyboard()
            } catch {
                self.error = Friendly.message(error)
            }
        }
    }
}
