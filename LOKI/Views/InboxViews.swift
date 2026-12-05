import SwiftUI

/// Notifications and private messages, in one place.
struct InboxView: View {
    @Environment(Inbox.self) private var inbox
    @Environment(\.dismiss) private var dismiss
    let openPost: (UUID) -> Void

    enum Tab: String, CaseIterable { case notifications = "Notifications", messages = "Messages" }
    @State private var tab: Tab = .notifications
    @State private var path: [UUID] = []
    @State private var router = Router.shared
    @State private var filter: Filter = .all
    @State private var showSettings = false

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if Features.privateChat {
                        Picker("Inbox", selection: $tab) {
                            Text(inbox.unreadNotifications > 0 ? "Notifications (\(inbox.unreadNotifications))" : "Notifications").tag(Tab.notifications)
                            Text(inbox.unreadChats > 0 ? "Messages (\(inbox.unreadChats))" : "Messages").tag(Tab.messages)
                        }
                        .pickerStyle(.segmented)
                    }
                    ErrorLine(text: inbox.error)
                    if tab == .notifications { notifications } else { messages }
                }
                .padding(20)
            }
            .backToTop()
            .lokiBackdrop()
            .refreshable { await inbox.load() }
            .navigationTitle("Notifications")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: UUID.self) { id in ChatView(threadID: id) }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("Notification settings")
                }
                if tab == .notifications && inbox.unreadNotifications > 0 {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Mark all read") { Task { await inbox.markRead() } }
                    }
                }
            }
        }
        .tint(Color.lokiAccent)
        .task {
            await inbox.load()
            openRequestedThread()
        }
        .onChange(of: router.openThread) { openRequestedThread() }
        .sheet(isPresented: $showSettings) {
            NavigationStack {
                ScrollView { NotificationSettings().padding(20) }
                    .lokiBackdrop()
                    .navigationTitle("Notification settings")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showSettings = false } } }
            }
            .tint(Color.lokiAccent)
        }
    }

    private func openRequestedThread() {
        if let id = router.openThread {
            tab = .messages
            path = [id]
            router.openThread = nil
        }
    }

    // MARK: Notifications

    enum Filter: String, CaseIterable, Identifiable {
        case all = "All", community = "From LOKI", markups = "Markups", votes = "Thumbs up", milestones = "Milestones", daily = "Argument of the day"
        var id: String { rawValue }
        var group: String? {
            switch self {
            case .all: nil
            case .community: "community"
            case .markups: "markups"
            case .votes: "votes"
            case .milestones: "milestones"
            case .daily: "daily"
            }
        }
    }

    private var shown: [AppNotification] {
        guard let g = filter.group else { return inbox.notifications }
        return inbox.notifications.filter { $0.group == g }
    }

    /// Today, This week, Earlier.
    private var sections: [(String, [AppNotification])] {
        let cal = Calendar.current
        let weekAgo = cal.date(byAdding: .day, value: -7, to: .now) ?? .now
        let today = shown.filter { cal.isDateInToday($0.createdAt) }
        let week = shown.filter { !cal.isDateInToday($0.createdAt) && $0.createdAt >= weekAgo }
        let earlier = shown.filter { $0.createdAt < weekAgo }
        return [("Today", today), ("This week", week), ("Earlier", earlier)].filter { !$0.1.isEmpty }
    }

    @ViewBuilder
    private var notifications: some View {
        if filter == .all || filter == .community {
            PollsSection()
        }
        ScrollView(.horizontal, showsIndicators: false) {
            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(Filter.allCases) { f in
                        Button {
                            withAnimation(.smooth(duration: 0.2)) { filter = f }
                        } label: {
                            Text(f.rawValue)
                                .font(LokiFont.uiBold(13, relativeTo: .footnote))
                                .foregroundStyle(filter == f ? Color.lokiAccent : Color.lokiInk)
                                .padding(.horizontal, 12).padding(.vertical, 7)
                        }
                        .buttonStyle(.plain)
                        .glassEffect(filter == f ? .regular.tint(Color.lokiAccent.opacity(0.16)).interactive() : .regular.interactive(), in: Capsule())
                        .accessibilityAddTraits(filter == f ? .isSelected : [])
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .scrollClipDisabled()

        if inbox.loaded && shown.isEmpty {
            Card {
                SectionLabel(text: filter == .all ? "All caught up" : "Nothing here yet")
                Text(emptyText)
                    .font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }

        ForEach(sections, id: \.0) { title, items in
            SectionLabel(text: title).padding(.top, 6)
            VStack(spacing: 10) {
                ForEach(items) { n in row(n) }
            }
        }
    }

    private var emptyText: String {
        switch filter {
        case .all: "You'll hear here when someone marks up your work, finds it sound, when it reaches a milestone, and about the Argument of the day. Choose what reaches you with the gear above."
        case .markups: "When someone reviews your argument or bill, or uses your suggestion, it shows here."
        case .votes: "When readers find your post sound, you'll see a thumbs up here. Voters stay anonymous."
        case .milestones: "Reaching a verified tier, or being used in court, shows here."
        case .daily: "Each morning's Argument of the day shows here, if you've chosen it."
        case .community: "Announcements from LOKI's moderators, and polls asking the community what to build next, show here."
        }
    }

    private func tint(_ n: AppNotification) -> Color {
        switch n.group {
        case "votes": .lokiOK
        case "milestones", "daily": .lokiBrass
        default: .lokiAccent
        }
    }

    private func row(_ n: AppNotification) -> some View {
        Button {
            Task { await inbox.markRead([n.id]) }
            if let thread = n.threadID {
                tab = .messages
                path = [thread]
            } else if let post = n.postID {
                dismiss()
                openPost(post)
            }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: n.symbol)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(n.isUnread ? tint(n) : Color.lokiMuted)
                    .frame(width: 36, height: 36)
                    .background(tint(n).opacity(n.isUnread ? 0.14 : 0.06), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(n.title)
                        .font(n.isUnread ? LokiFont.uiBold(15) : LokiFont.ui(15))
                        .foregroundStyle(Color.lokiInk)
                    Text(n.body)
                        .font(n.kind == "daily" ? LokiFont.serifBold(16) : LokiFont.serif(15))
                        .foregroundStyle(Color.lokiInk.opacity(0.88))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        Text(n.createdAt.formatted(.relative(presentation: .named)))
                        if n.kind == "daily" { Text("· Tap to read and vote") }
                    }
                    .font(LokiFont.ui(12, relativeTo: .caption))
                    .foregroundStyle(Color.lokiMuted)
                }
                Spacer(minLength: 0)
                if n.isUnread {
                    Circle().fill(tint(n)).frame(width: 9, height: 9).accessibilityLabel("Unread")
                }
            }
            .padding(12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .glassEffect(n.isUnread ? .regular.tint(tint(n).opacity(0.08)).interactive() : .regular.interactive(),
                     in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contextMenu {
            if n.isUnread {
                Button("Mark as read", systemImage: "envelope.open") { Task { await inbox.markRead([n.id]) } }
            }
            Button("Notification settings", systemImage: "gearshape") { showSettings = true }
        }
    }

    // MARK: Messages

    @ViewBuilder
    private var messages: some View {
        Text("Private chats start with a request the other person accepts. Nobody else can read them, not even moderators, unless one of you reports the chat.")
            .font(LokiFont.ui(13, relativeTo: .footnote))
            .foregroundStyle(Color.lokiMuted)
            .fixedSize(horizontal: false, vertical: true)
        if inbox.loaded && inbox.chats.isEmpty {
            Card {
                SectionLabel(text: "No messages")
                Text("To start one, open a post and tap Message the author.")
                    .font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
            }
        }
        ForEach(inbox.chats) { chat in
            NavigationLink(value: chat.id) {
                HStack(alignment: .top, spacing: 12) {
                    Seal(initial: String(chat.otherName.prefix(1)).uppercased(), size: 38)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(chat.otherName)
                                .font(chat.unread || chat.needsMyAnswer ? LokiFont.uiBold(15) : LokiFont.ui(15))
                                .foregroundStyle(Color.lokiInk)
                                .lineLimit(1)
                            Spacer()
                            Text(statusText(chat))
                                .font(LokiFont.ui(12, relativeTo: .caption))
                                .foregroundStyle(chat.needsMyAnswer ? Color.lokiAccent : Color.lokiMuted)
                        }
                        if let about = chat.aboutAnonymousPost {
                            Text("About your anonymous post “\(about)”")
                                .font(LokiFont.ui(12, relativeTo: .caption))
                                .foregroundStyle(Color.lokiMuted)
                                .lineLimit(1)
                        }
                        if let last = chat.lastMessage {
                            Text((chat.lastIsMine ? "You: " : "") + last)
                                .font(LokiFont.serif(14))
                                .foregroundStyle(Color.lokiInk.opacity(0.8))
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                    }
                }
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Divider().overlay(Color.lokiLine)
        }
    }

    private func statusText(_ chat: ChatThread) -> String {
        switch chat.status {
        case "requested": chat.iStarted ? "Waiting" : "Wants to chat"
        case "declined": "Declined"
        case "ended": "Ended"
        default: (chat.lastAt ?? chat.createdAt).formatted(.relative(presentation: .named))
        }
    }
}

/// One private conversation.
struct ChatView: View {
    let threadID: UUID
    @Environment(Inbox.self) private var inbox
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var messages: [ChatMessage] = []
    @State private var text = ""
    @State private var busy = false
    @State private var error: String?
    @State private var reporting = false
    @State private var confirmEnd = false
    @State private var screenNote: Theodore.ScreenNote?

    private var chat: ChatThread? { inbox.chats.first { $0.id == threadID } }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if let chat {
                        if let about = chat.aboutAnonymousPost {
                            Text("About your anonymous post “\(about)”. They don't know it's you.")
                                .font(LokiFont.ui(12, relativeTo: .caption))
                                .foregroundStyle(Color.lokiMuted)
                        }
                        ForEach(messages) { m in bubble(m).id(m.id) }
                        statusArea(chat)
                    }
                    ErrorLine(text: error)
                }
                .padding(20)
            }
            .onChange(of: messages.count) {
                if let last = messages.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if chat?.isOpen == true { composer }
        }
        .lokiBackdrop()
        .scrollDismissesKeyboard(.interactively)
        .keyboardDoneButton()
        .navigationTitle(chat?.otherName ?? "Chat")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { reporting = true } label: { Label("Report this chat…", systemImage: "flag") }
                    if chat?.status == "accepted" || chat?.status == "requested" {
                        Button(role: .destructive) { confirmEnd = true } label: { Label("End chat", systemImage: "xmark.circle") }
                    }
                } label: { Image(systemName: "ellipsis.circle") }
                .accessibilityLabel("Chat options")
            }
        }
        .task {
            // Check for new messages every few seconds while the chat is open.
            while !Task.isCancelled {
                await refresh()
                try? await Task.sleep(for: .seconds(5))
            }
        }
        .confirmationDialog("End this chat?", isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("End chat", role: .destructive) { run { try await inbox.end(threadID) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Neither of you can send more messages. You can still block them from the post or their profile.")
        }
        .sheet(isPresented: $reporting) {
            ReportChatSheet { reason, note in
                try await inbox.report(threadID, reason: reason, note: note)
            }
        }
    }

    private func refresh() async {
        if let fresh = try? await inbox.messages(in: threadID), fresh != messages { messages = fresh }
        if chat?.unread == true { await inbox.markChatRead(threadID) }
    }

    private func bubble(_ m: ChatMessage) -> some View {
        HStack {
            if m.isMine { Spacer(minLength: 50) }
            VStack(alignment: m.isMine ? .trailing : .leading, spacing: 3) {
                Text(m.body)
                    .font(LokiFont.serif(16))
                    .foregroundStyle(m.isMine ? Color.lokiAccentInk : Color.lokiInk)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(m.isMine ? Color.lokiAccent : Color.lokiSurface,
                                in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(m.isMine ? Color.clear : Color.lokiLine, lineWidth: 1))
                    .textSelection(.enabled)
                Text(m.createdAt.formatted(date: .omitted, time: .shortened))
                    .font(LokiFont.ui(11, relativeTo: .caption2))
                    .foregroundStyle(Color.lokiMuted)
            }
            if !m.isMine { Spacer(minLength: 50) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel((m.isMine ? "You: " : "Them: ") + m.body)
    }

    @ViewBuilder
    private func statusArea(_ chat: ChatThread) -> some View {
        switch chat.status {
        case "requested" where chat.needsMyAnswer:
            Card {
                Text("\(chat.otherName) would like to chat.")
                    .font(LokiFont.serifBold(17)).foregroundStyle(Color.lokiInk)
                Text("If you accept, you can message each other privately. You can end the chat or report it any time.")
                    .font(LokiFont.ui(14)).foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Button { run { try await inbox.respond(threadID, accept: true) } } label: {
                        Text("Accept").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 32)
                    }
                    .buttonStyle(.glassProminent).tint(Color.lokiOK)
                    Button { run { try await inbox.respond(threadID, accept: false) } } label: {
                        Text("Decline").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 32)
                    }
                    .buttonStyle(.glass)
                }
                .disabled(busy)
            }
        case "requested":
            note("Request sent. You can keep talking once they accept.")
        case "declined":
            note(chat.iStarted ? "They declined. You can ask again in 30 days." : "You declined this chat.")
        case "ended":
            note("This chat has ended.")
        default:
            EmptyView()
        }
    }

    private func note(_ s: String) -> some View {
        Text(s)
            .font(LokiFont.ui(13, relativeTo: .footnote))
            .foregroundStyle(Color.lokiMuted)
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
            .padding(.top, 6)
    }

    private var composer: some View {
        VStack(spacing: 6) {
            if let screenNote {
                ScreenNoteView(note: screenNote, onEdit: { self.screenNote = nil },
                               onPostAnyway: { self.screenNote = nil; send(skipCheck: true) })
            }
            HStack(alignment: .bottom, spacing: 8) {
                TextField("Message", text: $text, prompt: Text("Message").foregroundStyle(Color.lokiMuted), axis: .vertical)
                    .font(LokiFont.serif(17))
                    .lineLimit(1...5)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .lokiGlass(RoundedRectangle(cornerRadius: 18, style: .continuous))
                Button { send() } label: {
                    Image(systemName: "arrow.up").font(.body.weight(.bold)).frame(width: 36, height: 36)
                }
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.circle)
                .tint(Color.lokiAccent)
                .disabled(busy || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel("Send")
            }
            Text("Private. No privileged or confidential client information.")
                .font(LokiFont.ui(11, relativeTo: .caption2))
                .foregroundStyle(Color.lokiMuted)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private func send(skipCheck: Bool = false) {
        let body = text
        guard !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !busy else { return }
        busy = true
        error = nil
        Task {
            defer { busy = false }
            if !skipCheck && model.settings.aiScreening, let found = await Theodore.screen(body) {
                screenNote = found
                return
            }
            do {
                try await inbox.send(body, in: threadID)
                text = ""
                await refresh()
            } catch {
                self.error = Friendly.message(error)
            }
        }
    }

    private func run(_ work: @escaping () async throws -> Void) {
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do { try await work(); await refresh() } catch { self.error = Friendly.message(error) }
        }
    }
}

/// Ask someone to chat, with a short introduction.
struct RequestChatSheet: View {
    let toName: String
    let send: (String) async throws -> UUID
    let onStarted: (UUID) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model

    @State private var note = ""
    @State private var busy = false
    @State private var error: String?
    @State private var screenNote: Theodore.ScreenNote?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Message \(toName)")
                        .font(LokiFont.serifBold(22, relativeTo: .title2))
                        .foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("They'll see a chat request with your note and your pen name. Nothing else is shared until they accept. You can send 5 requests a day.")
                        .font(LokiFont.ui(14))
                        .foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                    LokiField(label: "Introduce yourself", text: $note,
                              prompt: "e.g. I'm a 2L working on the same issue. Could we compare notes?", axis: .vertical, lines: 2...6)
                    Text("No privileged or confidential client information.")
                        .font(LokiFont.ui(12, relativeTo: .caption))
                        .foregroundStyle(Color.lokiMuted)
                    if let screenNote {
                        ScreenNoteView(note: screenNote, onEdit: { self.screenNote = nil },
                                       onPostAnyway: { self.screenNote = nil; submit(skipCheck: true) })
                    }
                    ErrorLine(text: error)
                    PrimaryButton(title: "Send request", busy: busy) { submit() }
                        .disabled(note.trimmingCharacters(in: .whitespacesAndNewlines).count < 2)
                }
                .padding(20)
            }
            .lokiBackdrop()
            .keyboardDoneButton()
            .navigationTitle("Chat request")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .tint(Color.lokiAccent)
    }

    private func submit(skipCheck: Bool = false) {
        busy = true
        error = nil
        Task {
            defer { busy = false }
            if !skipCheck && model.settings.aiScreening, let found = await Theodore.screen(note) {
                screenNote = found
                return
            }
            do {
                let id = try await send(note)
                dismiss()
                onStarted(id)
            } catch {
                self.error = Friendly.message(error)
            }
        }
    }
}

/// Reporting a chat shares its recent messages with moderators.
struct ReportChatSheet: View {
    let report: (String, String) async throws -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var reason = FlagReason.all[0].name
    @State private var note = ""
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Reporting shares this chat's recent messages with LOKI's moderators so they can act. It also ends the chat.")
                        .font(LokiFont.serif(16))
                        .foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                    Picker("Guideline", selection: $reason) {
                        ForEach(FlagReason.all.indices, id: \.self) { i in
                            Text(FlagReason.all[i].name).tag(FlagReason.all[i].name)
                        }
                    }
                    .pickerStyle(.menu)
                    LokiField(label: "Anything else? (optional)", text: $note, prompt: "", axis: .vertical, lines: 2...5)
                    ErrorLine(text: error)
                    PrimaryButton(title: "Report and end chat", busy: busy) {
                        busy = true
                        Task {
                            defer { busy = false }
                            do { try await report(reason, note); dismiss() } catch { self.error = Friendly.message(error) }
                        }
                    }
                }
                .padding(20)
            }
            .lokiBackdrop()
            .keyboardDoneButton()
            .navigationTitle("Report chat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .tint(Color.lokiAccent)
    }
}
