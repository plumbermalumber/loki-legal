import SwiftUI
import Supabase

// MARK: Author profile (only what's already public)

struct AuthorView: View {
    let authorID: UUID
    @Environment(Library.self) private var library
    @Environment(Inbox.self) private var inbox
    @Environment(\.dismiss) private var dismiss
    let openPost: (UUID) -> Void

    @State private var profile: Profile?
    @State private var joined: Date?
    @State private var messaging = false
    @State private var confirmBlock = false

    private struct Row: Decodable {
        let profile: Profile
        let joined: Date?
        init(from decoder: Decoder) throws {
            profile = try Profile(from: decoder)
            let c = try decoder.container(keyedBy: K.self)
            joined = c.dateIfPresent(.created_at)
        }
        enum K: String, CodingKey { case created_at }
    }

    private var posts: [Post] { library.posts.filter { $0.authorID == authorID } }
    private var isMe: Bool { posts.first?.isMine == true }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let profile {
                        VStack(spacing: 8) {
                            Seal(initial: profile.initial, size: 72, seed: authorID.uuidString)
                            Text(profile.penName).font(LokiFont.serifBold(24, relativeTo: .title2)).foregroundStyle(Color.lokiInk)
                            Text(profile.role).font(LokiFont.ui(14)).foregroundStyle(Color.lokiMuted)
                            if let joined {
                                Text("Member since \(joined.formatted(.dateTime.month(.wide).year()))")
                                    .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        if !profile.bio.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(profile.bio).font(LokiFont.serif(17)).foregroundStyle(Color.lokiInk)
                                    .fixedSize(horizontal: false, vertical: true)
                                if profile.bioAI { Badge(label: "AI-assisted", symbol: "✦", tint: .lokiBrass) }
                            }
                        }
                        if !profile.interests.isEmpty {
                            Text("Interests: " + profile.interests.joined(separator: " · "))
                                .font(LokiFont.ui(14)).foregroundStyle(Color.lokiMuted)
                        }
                        Text(Profile.roleDisclaimer)
                            .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                            .fixedSize(horizontal: false, vertical: true)
                        if !isMe {
                            HStack(spacing: 10) {
                                if Features.privateChat {
                                    Button { messaging = true } label: {
                                        Label("Message", systemImage: "envelope").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 32)
                                    }
                                    .buttonStyle(.glassProminent).tint(Color.lokiAccent)
                                }
                                Button(role: .destructive) { confirmBlock = true } label: {
                                    Label("Block", systemImage: "nosign").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 32)
                                }
                                .buttonStyle(.glass)
                            }
                        }
                        SectionLabel(text: "Posts under this pen name · \(posts.count)")
                        ForEach(posts) { post in
                            Button { dismiss(); openPost(post.id) } label: { PostCard(post: post) }
                                .buttonStyle(.plain)
                        }
                        Text("Profiles show only what members choose to share. Anonymous posts never appear here.")
                            .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                    } else {
                        ProgressView().frame(maxWidth: .infinity).padding(.top, 60)
                    }
                }
                .padding(20)
            }
            .lokiBackdrop()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .sheet(isPresented: $messaging) {
                RequestChatSheet(toName: profile?.penName ?? "this member",
                                 send: { note in try await inbox.requestChat(post: nil, user: authorID, note: note) },
                                 onStarted: { id in
                                     dismiss()
                                     Router.shared.openThread = id
                                     Router.shared.openInbox = true
                                 })
            }
            .confirmationDialog("Block \(profile?.penName ?? "this member")?", isPresented: $confirmBlock, titleVisibility: .visible) {
                Button("Block", role: .destructive) {
                    if let id = posts.first?.id {
                        Task { try? await library.block(authorOf: .post(id)); dismiss() }
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("You won't see their posts or markups. They aren't told.")
            }
        }
        .tint(Color.lokiAccent)
        .task {
            let rows: [Row]? = try? await supabase.from("profiles")
                .select("id,pen_name,role,bio,bio_ai,interests,created_at")
                .eq("id", value: authorID).execute().value
            profile = rows?.first?.profile
            joined = rows?.first?.joined
        }
    }
}

// MARK: Contact, problems and suggestions

struct ContactView: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    static let email = "martinjpalumbo@icloud.com"

    enum Kind: String, CaseIterable { case problem, feature, other
        var label: String {
            switch self {
            case .problem: "Report a problem"
            case .feature: "Suggest a feature"
            case .other: "Something else"
            }
        }
        var detail: String {
            switch self {
            case .problem: "Something broke or looked wrong"
            case .feature: "An idea to make LOKI better"
            case .other: "Questions, praise, anything"
            }
        }
        var symbol: String {
            switch self {
            case .problem: "exclamationmark.bubble"
            case .feature: "lightbulb"
            case .other: "ellipsis.bubble"
            }
        }
    }

    @State private var kind: Kind = .problem
    @State private var text = ""
    @State private var busy = false
    @State private var error: String?
    @State private var sent = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if sent {
                        VStack(spacing: 12) {
                            Image(systemName: "checkmark.seal")
                                .font(.system(size: 44, weight: .light))
                                .foregroundStyle(Color.lokiOK)
                            Text("Thank you.").font(LokiFont.serifBold(26, relativeTo: .title2)).foregroundStyle(Color.lokiInk)
                            Text("A real person reads every message.")
                                .font(LokiFont.serif(17)).foregroundStyle(Color.lokiInk)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                        PrimaryButton(title: "Done") { dismiss() }
                    } else {
                        Text("A real person reads every message.")
                            .font(LokiFont.serif(17)).foregroundStyle(Color.lokiInk)
                        SectionLabel(text: "What's it about?")
                        VStack(spacing: 10) {
                            ForEach(Kind.allCases, id: \.self) { k in kindCard(k) }
                        }
                        LokiField(label: "Your message", text: $text, prompt: prompt, axis: .vertical, lines: 5...14)
                        Text("We include the app version so we can find problems. Nothing else about your phone is sent.")
                            .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                            .fixedSize(horizontal: false, vertical: true)
                        ErrorLine(text: error)
                        PrimaryButton(title: "Send", busy: busy, action: send)
                            .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).count < 3)
                        Divider().overlay(Color.lokiLine).padding(.vertical, 6)
                        SectionLabel(text: "Or email instead")
                        Button {
                            if let url = URL(string: "mailto:\(Self.email)?subject=LOKI%20-%20\(kind.label.replacingOccurrences(of: " ", with: "%20"))") { openURL(url) }
                        } label: {
                            Label(Self.email, systemImage: "envelope")
                                .font(LokiFont.uiBold(15))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                    }
                }
                .padding(20)
            }
            .lokiBackdrop()
            .keyboardDoneButton()
            .navigationTitle("Contact")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .tint(Color.lokiAccent)
    }

    private func kindCard(_ k: Kind) -> some View {
        let on = kind == k
        return Button {
            withAnimation(.smooth(duration: 0.2)) { kind = k }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: k.symbol)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(on ? Color.lokiAccent : Color.lokiMuted)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(k.label)
                        .font(LokiFont.uiBold(16, relativeTo: .headline))
                        .foregroundStyle(Color.lokiInk)
                    Text(k.detail)
                        .font(LokiFont.ui(13, relativeTo: .footnote))
                        .foregroundStyle(Color.lokiMuted)
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Image(systemName: on ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(on ? Color.lokiAccent : Color.lokiLine)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .glassEffect(on ? .regular.tint(Color.lokiAccent.opacity(0.12)).interactive() : .regular.interactive(),
                     in: RoundedRectangle(cornerRadius: 18))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var prompt: String {
        switch kind {
        case .problem: "What happened, and what did you expect?"
        case .feature: "What would make LOKI better for you?"
        case .other: "Questions, praise, anything"
        }
    }

    private func send() {
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do {
                try await library.sendFeedback(kind: kind.rawValue, body: text)
                sent = true
            } catch {
                self.error = Friendly.message(error)
            }
        }
    }
}

// MARK: Used in court

struct CourtUseSection: View {
    let post: Post
    let thread: PostThread
    @State private var reporting = false
    @State private var error: String?

    var body: some View {
        Fold(title: "Used in court", count: thread.courtUses.count) {
            Text("Members report cases where this was argued. Only public court records, with a link to the docket or opinion.")
                .font(LokiFont.ui(13, relativeTo: .footnote))
                .foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(thread.courtUses) { use in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(use.court).font(LokiFont.uiBold(15)).foregroundStyle(Color.lokiInk)
                        Spacer()
                        Text(use.resultLabel)
                            .font(LokiFont.uiBold(13))
                            .foregroundStyle(use.result == "lost" ? Color.lokiWarn : Color.lokiOK)
                        ContentMenu(target: .courtUse(use.id), isMine: use.isMine, alreadyFlagged: use.myFlagged,
                                    onDelete: use.isMine ? { remove(use.id) } : nil)
                    }
                    Text("Decided \(use.decided) · reported by \(use.isMine ? "you" : use.reporterName)")
                        .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                    if use.hidden { HiddenNotice(noun: "report", note: "") }
                    if let url = URL(string: use.docketURL) {
                        Link("View the public record ↗", destination: url).font(LokiFont.ui(14))
                    }
                }
                Divider().overlay(Color.lokiLine)
            }
            ErrorLine(text: error)
            if !post.hidden && !post.unpublished {
                Button { reporting = true } label: {
                    Label("Report a use in court", systemImage: "building.columns")
                        .font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 32)
                }
                .buttonStyle(.glass)
            }
        }
        .sheet(isPresented: $reporting) { ReportCourtUseSheet(thread: thread) }
    }

    private func remove(_ id: UUID) {
        Task {
            do { try await thread.deleteCourtUse(id) } catch { self.error = Friendly.message(error) }
        }
    }
}

struct ReportCourtUseSheet: View {
    let thread: PostThread
    @Environment(\.dismiss) private var dismiss
    @State private var court = ""
    @State private var decided = ""
    @State private var result = "won"
    @State private var url = ""
    @State private var isPublic = false
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Share a finished case where this argument was raised. Results are self-reported, so the link to the public record is required.")
                        .font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                    LokiField(label: "Court", text: $court, prompt: "e.g. Superior Court, King County")
                    LokiField(label: "When it was decided", text: $decided, prompt: "e.g. March 2026")
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Result").font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiInk)
                        Picker("Result", selection: $result) {
                            Text("Won").tag("won")
                            Text("Partly won").tag("partly_won")
                            Text("Lost").tag("lost")
                        }
                        .pickerStyle(.segmented)
                    }
                    LokiField(label: "Link to the public docket or opinion", text: $url, prompt: "https://www.courtlistener.com/…")
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Toggle(isOn: $isPublic) {
                        Text("This is a public record. Nothing sealed, privileged or confidential, and no client's name unless it's already in the public record.")
                            .font(LokiFont.ui(14)).foregroundStyle(Color.lokiInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    ErrorLine(text: error)
                    PrimaryButton(title: "Share report", busy: busy, action: submit)
                }
                .padding(20)
            }
            .lokiBackdrop()
            .keyboardDoneButton()
            .navigationTitle("Used in court")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .tint(Color.lokiAccent)
    }

    private func submit() {
        let link = url.trimmingCharacters(in: .whitespacesAndNewlines)
        if court.trimmingCharacters(in: .whitespaces).count < 3 { error = "Name the court."; return }
        if decided.trimmingCharacters(in: .whitespaces).count < 4 { error = "Add when it was decided."; return }
        if !link.lowercased().hasPrefix("https://") || URL(string: link)?.host == nil { error = "Add a full link starting with https://"; return }
        if !isPublic { error = "Confirm it's a public record."; return }
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do {
                try await thread.reportCourtUse(court: court, decided: decided, result: result, url: link)
                dismiss()
            } catch {
                self.error = Friendly.message(error)
            }
        }
    }
}

// MARK: Argument of the day

struct ArgumentOfTheDayCard: View {
    let post: Post

    var body: some View {
        NavigationLink(value: post.id) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("ARGUMENT OF THE DAY")
                        .font(LokiFont.uiBold(12, relativeTo: .caption))
                        .tracking(1.4)
                        .foregroundStyle(Color.lokiBrass)
                    Spacer()
                    Text(Date().formatted(.dateTime.month(.abbreviated).day()))
                        .font(LokiFont.ui(12, relativeTo: .caption))
                        .foregroundStyle(Color.lokiMuted)
                }
                Text(post.title)
                    .font(LokiFont.display(26, relativeTo: .title2))
                    .foregroundStyle(Color.lokiInk)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(post.thesis)
                    .font(LokiFont.serif(16))
                    .foregroundStyle(Color.lokiInk.opacity(0.85))
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                Text("\(post.byline) · \(post.soundCount) sound · Read it and vote")
                    .font(LokiFont.ui(12, relativeTo: .caption))
                    .foregroundStyle(Color.lokiMuted)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .lokiSurface(radius: 16, interactive: true, rim: .lokiBrass)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens today's argument")
    }
}

// MARK: Ideas (private)

struct IdeasSection: View {
    let onStartDraft: (Idea) -> Void
    @State private var store = IdeaStore.shared
    @State private var newIdea = ""
    @State private var shown = 5

    var body: some View {
        Card {
            SectionLabel(text: "Ideas · \(store.ideas.count)")
            Text("Private notes and drafts. Only you can see them. Speak one into your Apple Watch, type it here, or save one from Claude, ChatGPT or Gemini with your connector.")
                .font(LokiFont.ui(13, relativeTo: .footnote))
                .foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .bottom, spacing: 8) {
                LokiField(label: "New idea", text: $newIdea, prompt: "Jot it down", axis: .vertical, lines: 1...4)
                Button {
                    let text = newIdea
                    newIdea = ""
                    Task { await store.add(text) }
                } label: {
                    Image(systemName: "plus").font(.body.weight(.bold)).frame(width: 34, height: 34)
                }
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.circle)
                .tint(Color.lokiAccent)
                .disabled(newIdea.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel("Save idea")
            }
            if let error = store.error { ErrorLine(text: error) }
            ForEach(store.ideas.prefix(shown)) { idea in
                VStack(alignment: .leading, spacing: 6) {
                    if idea.isDraft {
                        HStack(spacing: 6) {
                            Badge(label: idea.kind == "bill" ? "Draft bill" : "Draft argument", tint: .lokiAccent, interactive: false)
                            if idea.aiAssisted { Badge(label: "AI-assisted", symbol: "✦", tint: .lokiBrass, interactive: false) }
                        }
                        if !idea.title.isEmpty {
                            Text(idea.title).font(LokiFont.serifBold(17)).foregroundStyle(Color.lokiInk)
                        }
                    }
                    Text(idea.isDraft && !idea.thesis.isEmpty ? idea.thesis : idea.body)
                        .lineLimit(idea.isDraft ? 4 : nil)
                        .font(LokiFont.serif(16))
                        .foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                    HStack(spacing: 14) {
                        Label("\(idea.sourceLabel) · \(idea.createdAt.formatted(date: .abbreviated, time: .shortened))",
                              systemImage: idea.sourceSymbol)
                            .font(LokiFont.ui(12, relativeTo: .caption))
                            .foregroundStyle(Color.lokiMuted)
                        Spacer()
                        Button(idea.isDraft ? "Review and edit" : "Start a draft") { onStartDraft(idea) }
                            .font(LokiFont.uiBold(13))
                        Button(role: .destructive) { Task { await store.delete(idea.id) } } label: {
                            Image(systemName: "trash")
                        }
                        .font(LokiFont.ui(13))
                        .accessibilityLabel("Delete idea")
                    }
                }
                .padding(.vertical, 4)
                Divider().overlay(Color.lokiLine)
            }
            if store.ideas.count > shown {
                Button("Show \(min(5, store.ideas.count - shown)) more of \(store.ideas.count - shown)") { shown += 5 }
                    .font(LokiFont.uiBold(14))
            } else if shown > 5 {
                Button("Show fewer") { shown = 5 }
                    .font(LokiFont.uiBold(14))
            }
        }
        .task { await store.load() }
    }
}
