import SwiftUI

/// The full argument or bill: text first, then voting, then the author's tools.
struct PostDetailView: View {
    let id: UUID
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.goHome) private var goHome
    @Environment(Inbox.self) private var inbox
    @State private var messaging = false
    @State private var reporting = false
    @State private var showingAuthor: UUID?
    @State private var confirmUnpublish = false

    @State private var revising = false
    @State private var confirmDelete = false
    @State private var error: String?
    @State private var thread: PostThread
    @State private var proposing = false
    @State private var openEdit: ProposedEdit?
    @State private var openVersion: HistoryEntry?
    @State private var threadError: String?

    init(id: UUID) {
        self.id = id
        _thread = State(initialValue: PostThread(postID: id))
    }

    var body: some View {
        Group {
            if let post = library.post(id) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        if post.unpublished {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "eye.slash").foregroundStyle(Color.lokiMuted).accessibilityHidden(true)
                                Text("Unpublished. Only you can see this. Its votes and markups are saved and come back when you republish.")
                                    .font(LokiFont.ui(13, relativeTo: .footnote))
                                    .foregroundStyle(Color.lokiInk)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.lokiMuted.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        if post.hidden {
                            HiddenNotice(noun: post.kind.label.lowercased(),
                                         note: post.modNote.isEmpty ? "" : "\(post.modNote) Revise it to fix the problem, and a moderator will take another look.")
                        }
                        header(post)
                        thesis(post)
                        bodyText(post)
                        ExplainSimply(post: post)
                        if !post.citations.isEmpty { citations(post) }
                        VoteBar(post: post)
                        if post.isMine {
                            authorTools(post)
                            if !post.unpublished && !post.hidden { CertificateButton(post: post) }
                        } else if Features.privateChat && !post.hidden && !post.unpublished {
                            Button { messaging = true } label: {
                                Label("Message the author", systemImage: "envelope")
                                    .font(LokiFont.uiBold(15))
                                    .frame(maxWidth: .infinity, minHeight: 34)
                            }
                            .buttonStyle(.glass)
                        }
                        ChallengeLinks(post: post)
                        if post.votesOnly && !post.isMine {
                            Label("Votes only: the author asked for votes, not markups.", systemImage: "hand.raised")
                                .font(LokiFont.ui(13, relativeTo: .footnote))
                                .foregroundStyle(Color.lokiMuted)
                                .fixedSize(horizontal: false, vertical: true)
                        } else if !post.hidden && (post.isMine || !post.unpublished) {
                            MarkupSection(post: post)
                        }
                        if post.acceptedMarkupCount > 0 { ShapedByCommunity(post: post) }
                        CourtUseSection(post: post, thread: thread)
                        if Features.publicForum {
                            counterSection(post)
                            editsSection(post)
                            discussionSection(post)
                        }
                        if !thread.history.isEmpty { historySection(post) }
                        ErrorLine(text: threadError ?? thread.error)
                        if !post.isMine && !post.hidden && !post.unpublished {
                            Button { reporting = true } label: {
                                Label(post.myFlagged ? "You reported this" : "Report a problem", systemImage: "flag")
                                    .font(LokiFont.ui(14))
                                    .frame(maxWidth: .infinity, minHeight: 44)
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(Color.lokiMuted)
                            .disabled(post.myFlagged)
                            .accessibilityHint("For threats, private details and other guideline problems. Not for disagreeing.")
                        }
                        PersuasionNote()
                    }
                    .padding(20)
                }
                .scrollDismissesKeyboard(.interactively)
                .backToTop()
                .keyboardDoneButton()
                .refreshable {
                    await library.refresh()
                    await thread.load()
                }
                .task {
                    if !post.isMine { await library.recordView(post.id) }
                    await thread.load()
                }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(action: goHome) { ToolbarIcon(symbol: "house") }
                            .accessibilityLabel("Home")
                    }
                    if !post.unpublished && !post.hidden {
                        ToolbarItem(placement: .topBarTrailing) {
                            SaveButton(id: post.id)
                        }
                        ToolbarItem(placement: .topBarTrailing) {
                            ShareLink(item: Self.shareText(post), subject: Text(post.title)) {
                                ToolbarIcon(symbol: "square.and.arrow.up")
                            }
                            .accessibilityLabel("Share")
                        }
                    }
                    if !post.isMine {
                        ToolbarItem(placement: .topBarTrailing) {
                            ContentMenu(target: .post(post.id), isMine: false, alreadyFlagged: post.myFlagged,
                                        onBlocked: { dismiss() })
                        }
                    }
                }
                .sheet(isPresented: $reporting) {
                    FlagSheet(target: .post(post.id)).environment(library)
                }
                .sheet(isPresented: $messaging) {
                    RequestChatSheet(toName: post.anonymous ? "the author" : (post.authorName ?? "the author"),
                                     send: { note in try await inbox.requestChat(post: post.id, user: nil, note: note) },
                                     onStarted: { id in
                                         Router.shared.openThread = id
                                         Router.shared.openInbox = true
                                     })
                }
                .sheet(item: $showingAuthor) { author in
                    AuthorView(authorID: author) { id in
                        if id != post.id { Router.shared.openPost = id }
                    }
                    .environment(library)
                    .environment(inbox)
                }
                .sheet(isPresented: $proposing) {
                    ProposeEditView(post: post, thread: thread).environment(library)
                }
                .sheet(item: $openEdit) { edit in
                    EditThreadView(editID: edit.id, thread: thread).environment(library)
                }
                .sheet(item: $openVersion) { entry in
                    VersionSheet(entry: entry, nextBody: nextBody(after: entry, post: post))
                }
                .sheet(isPresented: $revising) {
                    NavigationStack {
                        ScrollView {
                            WriteView(editing: post) { _ in revising = false }
                                .padding(20)
                        }
                        .lokiBackdrop()
                        .scrollDismissesKeyboard(.interactively)
                        .keyboardDoneButton()
                        .navigationTitle(post.kind == .bill ? "Revise bill" : "Revise argument")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { revising = false } }
                        }
                    }
                    .tint(Color.lokiAccent)
                    .environment(library)
                }
            } else {
                ContentUnavailableView("This post isn't available", systemImage: "doc.questionmark",
                                       description: Text("It may have been deleted."))
            }
        }
        .lokiBackdrop()
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Sections

    private func header(_ post: Post) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text((post.kind == .bill ? "Proposed legislation · " : "") + post.category)
                .font(LokiFont.uiBold(12, relativeTo: .caption))
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(Color.lokiMuted)
            Text(post.title)
                .font(LokiFont.serifBold(26, relativeTo: .title))
                .foregroundStyle(Color.lokiInk)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            BadgeRow(post: post)
            VStack(alignment: .leading, spacing: 3) {
                if let author = post.authorID, !post.anonymous {
                    Button { showingAuthor = author } label: {
                        Text(bylineText(post)).underline(false)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Shows the author's profile")
                } else {
                    Text(bylineText(post))
                }
                if !post.whereLine.isEmpty { Text(post.whereLine) }
                if !post.lawName.isEmpty {
                    Text((post.kind == .bill ? "Amends or repeals: " : "Challenges: ") + post.lawName)
                }
            }
            .font(LokiFont.ui(13, relativeTo: .footnote))
            .foregroundStyle(Color.lokiMuted)
            .textSelection(.enabled)
            if post.isMine, let views = post.viewCount {
                Label("\(views) \(views == 1 ? "reader has" : "readers have") opened this. Only you can see this.",
                      systemImage: "eye")
                    .font(LokiFont.ui(13, relativeTo: .footnote))
                    .foregroundStyle(Color.lokiMuted)
            }
        }
    }

    private func bylineText(_ post: Post) -> String {
        var parts = [post.byline]
        if let role = post.authorRole, !post.anonymous { parts.append(role) }
        parts.append(post.createdAt.formatted(date: .abbreviated, time: .omitted))
        if post.version > 1 {
            parts.append("version \(post.version), revised \(post.updatedAt.formatted(date: .abbreviated, time: .omitted))")
        }
        return parts.joined(separator: " · ")
    }

    private func thesis(_ post: Post) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel(text: post.kind == .bill ? "What it does" : "Thesis")
            Text(post.thesis)
                .font(LokiFont.serifItalic(18, relativeTo: .body))
                .foregroundStyle(Color.lokiInk)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .padding(.leading, 14)
        .overlay(alignment: .leading) {
            Rectangle().fill(Color.lokiBrass).frame(width: 3)
        }
    }

    private func bodyText(_ post: Post) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: post.kind == .bill ? "Bill text" : "Argument")
            Text(post.body)
                .font(LokiFont.serif(17))
                .foregroundStyle(Color.lokiInk)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            if post.kind == .bill {
                BillExportButton(make: { BillPDF.bill(from: post) })
                    .font(LokiFont.uiBold(15))
                    .buttonStyle(.glass)
                    .padding(.top, 4)
            }
        }
    }

    private func citations(_ post: Post) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "Citations · \(post.citations.count)")
            ForEach(Array(post.citations.enumerated()), id: \.offset) { _, cite in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("§").foregroundStyle(Color.lokiBrass).accessibilityHidden(true)
                    Text(cite)
                        .font(LokiFont.serif(15, relativeTo: .subheadline))
                        .foregroundStyle(Color.lokiInk)
                        .textSelection(.enabled)
                }
            }
            ZeldaPanel(citations: post.citations)
                .padding(.top, 4)
        }
    }

    private func authorTools(_ post: Post) -> some View {
        Card {
            SectionLabel(text: "Your \(post.kind.label.lowercased())")
            Button {
                if post.unpublished {
                    Task {
                        do { try await library.setPublished(post.id, true) }
                        catch { self.error = Friendly.message(error) }
                    }
                } else {
                    confirmUnpublish = true
                }
            } label: {
                Label(post.unpublished ? "Republish" : "Unpublish (back to drafts)",
                      systemImage: post.unpublished ? "eye" : "eye.slash")
                    .font(LokiFont.uiBold(15))
                    .frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.glass)
            .confirmationDialog("Unpublish this \(post.kind.label.lowercased())?", isPresented: $confirmUnpublish, titleVisibility: .visible) {
                Button("Unpublish") {
                    Task {
                        do { try await library.setPublished(post.id, false) }
                        catch { self.error = Friendly.message(error) }
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("It leaves the library and only you can see it while you work. Its votes and markups are kept and come back when you republish. To stay live while you work, use Work in progress instead.")
            }
            Toggle(isOn: Binding(
                get: { post.inProgress },
                set: { value in
                    Task {
                        do { try await library.setInProgress(post.id, value) }
                        catch { self.error = Friendly.message(error) }
                    }
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Work in progress").font(LokiFont.ui(15)).foregroundStyle(Color.lokiInk)
                    Text(post.inProgress ? "Readers see you're still working on it." : "Shown as finished.")
                        .font(LokiFont.ui(12, relativeTo: .caption))
                        .foregroundStyle(Color.lokiMuted)
                }
            }
            HStack(spacing: 10) {
                Button { revising = true } label: {
                    Label("Revise", systemImage: "pencil").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glass)
                Button(role: .destructive) { confirmDelete = true } label: {
                    Label("Delete", systemImage: "trash").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glass)
            }
            ErrorLine(text: error)
        }
        .confirmationDialog("Delete this \(post.kind.label.lowercased())?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                Task {
                    do {
                        try await library.delete(post.id)
                        dismiss()
                    } catch {
                        self.error = Friendly.message(error)
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("It's removed for everyone, with its votes. This can't be undone.")
        }
    }
}

extension PostDetailView {
    // MARK: Community sections

    private func counterSection(_ post: Post) -> some View {
        let counters = thread.counters.sorted { a, b in
            (a.id == post.pinnedCounterID ? 0 : 1, a.createdAt) < (b.id == post.pinnedCounterID ? 0 : 1, b.createdAt)
        }
        return Fold(title: "The best case against", count: post.counterCount, startOpen: true) {
            if counters.isEmpty {
                Text("No one has made the case against yet. Good arguments survive their best counterargument.")
                    .font(LokiFont.ui(14))
                    .foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(counters) { c in
                let isPick = c.id == post.pinnedCounterID
                CommentRow(comment: c,
                           isPick: isPick,
                           pickLabel: post.isMine ? (isPick ? "Remove as my pick" : "Mark as the strongest case against me") : nil,
                           onPick: post.isMine ? { pin(isPick ? nil : c.id) } : nil,
                           onDelete: c.isMine ? { removeComment(c.id) } : nil,
                           onToggleSeen: post.isMine && !c.isMine ? { seen in markSeen(c.id, seen) } : nil)
                Divider().overlay(Color.lokiLine)
            }
            if !post.hidden && !post.unpublished {
                Composer(label: "Make the case against", prompt: "The strongest argument the other way",
                         buttonTitle: "Post counterargument") { text, ai in
                    try await thread.addComment(text, kind: "counter", ai: ai)
                    await library.refresh()
                }
            }
        }
    }

    private func editsSection(_ post: Post) -> some View {
        Fold(title: "Proposed edits", count: thread.openEdits.count) {
            if post.isMine {
                Text("Others can propose changes to your \(post.kind.label.lowercased()). You decide what goes in.")
                    .font(LokiFont.ui(14))
                    .foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
            } else if !post.hidden {
                Button { proposing = true } label: {
                    Label("Propose an edit", systemImage: "pencil.line")
                        .font(LokiFont.uiBold(15))
                        .frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glass)
            }
            ForEach(thread.openEdits) { edit in
                Button { openEdit = edit } label: { EditRow(edit: edit) }
                    .buttonStyle(.plain)
                Divider().overlay(Color.lokiLine)
            }
            if !thread.closedEdits.isEmpty {
                DisclosureGroup("Closed · \(thread.closedEdits.count)") {
                    ForEach(thread.closedEdits) { edit in
                        Button { openEdit = edit } label: { EditRow(edit: edit) }
                            .buttonStyle(.plain)
                    }
                }
                .font(LokiFont.ui(14))
                .tint(Color.lokiMuted)
            }
        }
    }

    private func discussionSection(_ post: Post) -> some View {
        Fold(title: "Discussion", count: post.commentCount) {
            if thread.discussion.isEmpty {
                Text("No comments yet.")
                    .font(LokiFont.ui(14))
                    .foregroundStyle(Color.lokiMuted)
            }
            ForEach(thread.discussion) { c in
                CommentRow(comment: c, onDelete: c.isMine ? { removeComment(c.id) } : nil,
                           onToggleSeen: post.isMine && !c.isMine ? { seen in markSeen(c.id, seen) } : nil)
                Divider().overlay(Color.lokiLine)
            }
            if !post.hidden && !post.unpublished {
                Composer(label: "Add to the discussion", prompt: "Questions, support, sources",
                         buttonTitle: "Post comment") { text, ai in
                    try await thread.addComment(text, ai: ai)
                    await library.refresh()
                }
            }
        }
    }

    private func historySection(_ post: Post) -> some View {
        Fold(title: "Version history", count: thread.history.count + 1) {
            HStack {
                Text("Version \(post.version)").font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiInk)
                Text("current").font(LokiFont.ui(13)).foregroundStyle(Color.lokiMuted)
            }
            ForEach(thread.history) { entry in
                Button { openVersion = entry } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Version \(entry.version)").font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiInk)
                            Text("Replaced \(entry.replacedAt.formatted(date: .abbreviated, time: .omitted)) by \(entry.replacedBy)")
                                .font(LokiFont.ui(13)).foregroundStyle(Color.lokiMuted)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Color.lokiMuted)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func nextBody(after entry: HistoryEntry, post: Post) -> String {
        thread.history.first { $0.version == entry.version + 1 }?.body ?? post.body
    }

    // MARK: Actions

    private func pin(_ comment: UUID?) {
        Task {
            do {
                try await thread.pin(comment)
                await library.refresh()
                threadError = nil
            } catch {
                threadError = Friendly.message(error)
            }
        }
    }

    private func markSeen(_ id: UUID, _ seen: Bool) {
        Task {
            do { try await thread.markSeen(id, seen: seen) } catch { threadError = Friendly.message(error) }
        }
    }

    static func shareText(_ post: Post) -> String {
        "“\(post.title)” on LOKI\n\n\(post.thesis)\n\nOpen in LOKI: loki-legal://post/\(post.id.uuidString.lowercased())"
    }

    private func removeComment(_ id: UUID) {
        Task {
            do {
                try await thread.deleteComment(id)
                await library.refresh()
                threadError = nil
            } catch {
                threadError = Friendly.message(error)
            }
        }
    }
}

/// Sound / Not sound. Tap your choice again to take your vote back.
struct VoteBar: View {
    let post: Post
    @Environment(Library.self) private var library

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "Is it sound?")
            if post.isMine {
                Text("You can't vote on your own \(post.kind.label.lowercased()).")
                    .font(LokiFont.ui(14))
                    .foregroundStyle(Color.lokiMuted)
            } else {
                HStack(spacing: 10) {
                    voteButton(sound: true, title: "Sound", symbol: "checkmark")
                    voteButton(sound: false, title: "Not sound", symbol: "xmark")
                }
            }
            Text(tally)
                .font(LokiFont.ui(13, relativeTo: .footnote))
                .foregroundStyle(Color.lokiMuted)
                .contentTransition(.numericText())
                .animation(.smooth, value: post.soundCount + post.unsoundCount * 1000)
            Text("Sound means persuasive, not legal advice." + (post.waitingVoteCount > 0 ? " \(post.waitingVoteCount) newer vote\(post.waitingVoteCount == 1 ? "" : "s") will count soon." : ""))
                .font(LokiFont.ui(12, relativeTo: .caption))
                .foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
            if post.tierPaused {
                Label("Rating paused while a moderator checks unusual votes.", systemImage: "pause.circle")
                    .font(LokiFont.ui(12, relativeTo: .caption))
                    .foregroundStyle(Color.lokiWarn)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !post.isMine, let note = library.voterNote {
                Text(note)
                    .font(LokiFont.ui(12, relativeTo: .caption))
                    .foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let error = library.error, !post.isMine {
                ErrorLine(text: error)
            }
        }
        .sensoryFeedback(.selection, trigger: post.myVote)
    }

    private var tally: String {
        if post.totalVotes == 0 { return "No votes yet." }
        let pct = Int((Double(post.soundCount) / Double(post.totalVotes) * 100).rounded())
        return "\(post.soundCount) sound · \(post.unsoundCount) not sound · \(pct)% sound"
    }

    @ViewBuilder
    private func voteButton(sound: Bool, title: String, symbol: String) -> some View {
        let chosen = post.myVote == sound
        let button = Button {
            Task { await library.vote(post.id, sound: chosen ? nil : sound) }
        } label: {
            Label(title, systemImage: symbol)
                .font(LokiFont.uiBold(16, relativeTo: .body))
                .frame(maxWidth: .infinity, minHeight: 34)
        }
        .accessibilityValue(chosen ? "Your vote. Tap to take it back." : "")
        if chosen {
            button.buttonStyle(.glassProminent).tint(sound ? Color.lokiOK : Color.lokiWarn)
        } else {
            button.buttonStyle(.glass)
        }
    }
}
