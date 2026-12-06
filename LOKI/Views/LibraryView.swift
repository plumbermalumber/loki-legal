import SwiftUI
import FoundationModels

/// Browse and search everyone's arguments and bills.
///
/// It opens on three picks with nothing chosen. Searching or filtering shows matching posts,
/// a page at a time (no endless scrolling). Tapping LOKI or Home clears everything.
struct LibraryView: View {
    @Environment(Library.self) private var library
    @Environment(AppModel.self) private var model
    /// Changes each time LOKI or Home is tapped.
    var resetToken = 0
    var onOpen: (UUID) -> Void = { _ in }
    var onChallengeMe: () -> Void = {}

    static let pageSize = 15
    /// Settings: start searches with the member's interests chosen. On by default.
    static let interestsKey = "loki.searchWithInterests"

    @AppStorage(LibraryView.interestsKey) private var searchWithInterests = true
    /// Settings: let Apple's on-device model widen searches with related words. On by default.
    static let aiSearchKey = "loki.aiSearch"
    @AppStorage(LibraryView.aiSearchKey) private var aiSearch = true
    /// Related words from the on-device model, and the search text they were made for.
    @State private var aiTerms: [String] = []
    @State private var aiFor = ""
    @State private var query = LibraryQuery()
    @State private var shown = LibraryView.pageSize
    @State private var advanced = false
    /// Interests are filled in once per search; clearing them is respected until Home is tapped.
    @State private var interestsOffered = false
    @State private var soundList = false

    private var interestGroups: Set<String> {
        Legal.interestGroups(model.profile?.interests ?? [])
    }

    /// Exact matches first. With AI search help, then posts that use the related words.
    private func results(for q: LibraryQuery) -> [Post] {
        let exact = q.sorted(library.posts.filter(q.matches))
        let extra = aiExtras(for: q, excluding: Set(exact.map(\.id)))
        return exact + extra
    }

    private func aiExtras(for q: LibraryQuery, excluding ids: Set<UUID>) -> [Post] {
        guard aiSearch, !aiTerms.isEmpty, aiFor == q.text else { return [] }
        var loose = q
        loose.text = ""
        return q.sorted(library.posts.filter { p in
            guard !ids.contains(p.id), loose.matches(p) else { return false }
            let fields = [p.title, p.thesis, p.body, p.category, p.lawName]
            return aiTerms.contains { term in fields.contains { $0.localizedCaseInsensitiveContains(term) } }
        })
    }

    /// Asks the on-device model for related words a moment after typing stops.
    private func widen(_ text: String) async {
        let q = text.trimmingCharacters(in: .whitespaces)
        guard aiSearch, q.count >= 3, Theodore.availability == .ready else {
            aiTerms = []; aiFor = ""
            return
        }
        try? await Task.sleep(for: .milliseconds(700))
        guard !Task.isCancelled else { return }
        let terms = (try? await Theodore.searchTerms(for: q)) ?? []
        guard !Task.isCancelled else { return }
        aiTerms = terms
        aiFor = text
    }

    var body: some View {
        let matches = query.isActive ? results(for: query) : []
        VStack(spacing: 14) {
            searchField
            if query.hasFilters { filterSummary }
            discoverRow

            if let error = library.error {
                ErrorLine(text: error)
            }

            if !library.loaded {
                ProgressView().tint(Color.lokiMuted).padding(.vertical, 40)
            } else if !query.isActive {
                home
            } else if matches.isEmpty {
                emptyState
            } else {
                Text("\(matches.count) \(matches.count == 1 ? "match" : "matches")")
                    .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if aiSearch, !aiTerms.isEmpty, aiFor == query.text {
                    aiNote
                }
                LazyVStack(spacing: 12) {
                    ForEach(matches.prefix(shown)) { post in
                        NavigationLink(value: post.id) { PostCard(post: post) }
                            .buttonStyle(.plain)
                    }
                }
                ShowMore(shown: $shown, total: matches.count, page: Self.pageSize)
            }
        }
        .task(id: "\(query.text)|\(aiSearch)") { await widen(query.text) }
        .onChange(of: resetToken) { clear() }
        .onChange(of: query) { old, new in
            shown = Self.pageSize
            // The first time someone types, start with their interests (if they want that).
            if old.text.isEmpty, !new.text.isEmpty, new.groups.isEmpty, !interestsOffered,
               searchWithInterests, !interestGroups.isEmpty {
                interestsOffered = true
                query.groups = interestGroups
                query.groupsFromInterests = true
            }
        }
        .sheet(isPresented: $soundList) {
            SoundWeekView { id in
                soundList = false
                onOpen(id)
            }
            .environment(library)
            .environment(model)
        }
        .sheet(isPresented: $advanced) {
            AdvancedSearchSheet(query: $query) { results(for: $0).count }
        }
    }

    /// Three picks, nothing else, until someone searches or filters.
    @ViewBuilder private var home: some View {
        if let id = library.argumentOfTheDay, let today = library.post(id) {
            ArgumentOfTheDayCard(post: today)
        }
        if let id = library.contested, id != library.argumentOfTheDay, let split = library.post(id) {
            ContestedCard(post: split)
        }
        if let id = library.soundPick, let pick = library.post(id) {
            SoundWeekCard(post: pick, votes: library.soundWeek.first { $0.id == id }?.sound ?? 0) { soundList = true }
        }
        if library.posts.isEmpty { emptyState }
    }

    /// Surprise me and Challenge me: quiet text buttons, not more ovals.
    private var discoverRow: some View {
        HStack(spacing: 0) {
            Button {
                let pool = query.isActive ? results(for: query) : library.posts
                if let post = library.randomPost(from: pool) ?? pool.randomElement() { onOpen(post.id) }
            } label: {
                Label("Surprise me", systemImage: "shuffle").frame(maxWidth: .infinity, minHeight: 40)
            }
            .accessibilityHint("Opens a random argument or bill")
            Rectangle().fill(Color.lokiMuted.opacity(0.3)).frame(width: 1, height: 22)
            Button(action: onChallengeMe) {
                Label("Challenge me", systemImage: "figure.fencing").frame(maxWidth: .infinity, minHeight: 40)
            }
            .accessibilityHint("Pick something to argue against")
        }
        .font(LokiFont.ui(15))
        .foregroundStyle(Color.lokiGreen)
        .buttonStyle(.plain)
        .disabled(library.posts.isEmpty)
    }

    private func clear() {
        query = LibraryQuery()
        interestsOffered = false
        shown = Self.pageSize
    }

    /// One quiet line under the search bar saying what's filtered, with a way out.
    private var filterSummary: some View {
        HStack(spacing: 8) {
            Button { advanced = true } label: {
                HStack(spacing: 8) {
                    Image(systemName: "line.3.horizontal.decrease").foregroundStyle(Color.lokiMuted).accessibilityHidden(true)
                    Text(query.summary)
                        .font(LokiFont.ui(14)).foregroundStyle(Color.lokiInk).lineLimit(1)
                }
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens Advanced search")
            Spacer(minLength: 8)
            Button("Clear") {
                let text = query.text
                query = LibraryQuery()
                query.text = text
            }
            .font(LokiFont.uiBold(14))
        }
        .padding(.horizontal, 6)
    }

    /// Quick choices, plus Advanced search, tucked into the search bar.
    private var filterMenu: some View {
        Menu {
            Button("Advanced search", systemImage: "slider.horizontal.3") { advanced = true }
            Picker("Show", selection: $query.kind) {
                Text("Arguments and bills").tag(LibraryQuery.Kind?.none)
                ForEach(LibraryQuery.Kind.allCases) { Text($0.rawValue).tag(Optional($0)) }
            }
            Menu("Topic") {
                Button(query.groups.isEmpty ? "✓ All topics" : "All topics") { query.groups = []; query.groupsFromInterests = false }
                if !interestGroups.isEmpty {
                    Button(query.groups == interestGroups ? "✓ My interests" : "My interests") {
                        query.groups = interestGroups; query.groupsFromInterests = true
                    }
                }
                ForEach(Legal.groups.map { $0.name }, id: \.self) { name in
                    Button(query.groups == [name] ? "✓ \(name)" : name) { query.groups = [name]; query.groupsFromInterests = false }
                }
            }
            Toggle(isOn: $aiSearch) {
                Label("AI search help", systemImage: "sparkles")
            }
            Menu("Sort") {
                Picker("Sort", selection: $query.sort) {
                    ForEach(LibraryQuery.Sort.allCases) { Text($0.rawValue).tag($0) }
                }
            }
        } label: {
            Image(systemName: query.hasFilters ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                .font(.system(size: 20))
                .foregroundStyle(query.hasFilters ? Color.lokiAccent : Color.lokiMuted)
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(query.hasFilters ? "Filters on" : "Filter, sort and advanced search")
    }

    // MARK: Pieces

    /// Says plainly that AI helped this search, with a tappable label.
    private var aiNote: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Badge(label: "AI search help", symbol: "✦", tint: .lokiBrass)
            Text("Also looked for: \(aiTerms.prefix(6).joined(separator: ", "))")
                .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(Color.lokiMuted).accessibilityHidden(true)
            TextField("Search", text: $query.text, prompt: Text("Search arguments and bills").foregroundStyle(Color.lokiMuted))
                .font(LokiFont.serif(17))
                .foregroundStyle(Color.lokiInk)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !query.text.isEmpty {
                Button { query.text = "" } label: { Image(systemName: "xmark.circle.fill") }
                    .foregroundStyle(Color.lokiMuted)
                    .accessibilityLabel("Clear search")
            }
            filterMenu
        }
        .padding(.leading, 12).padding(.trailing, 4)
        .frame(minHeight: 44)
        .lokiGlass(Capsule())
    }

    private var emptyState: some View {
        Card {
            if library.posts.isEmpty {
                SectionLabel(text: "The library is empty")
                Text("Nothing's been posted yet. Be the first: tap Write.")
                    .font(LokiFont.serif(17)).foregroundStyle(Color.lokiInk)
            } else {
                SectionLabel(text: "No matches")
                Text(query.groupsFromInterests ? "Nothing in your interests matches. Try every topic." : "Nothing fits that search.")
                    .font(LokiFont.serif(17)).foregroundStyle(Color.lokiInk)
                if query.groupsFromInterests {
                    Button("Search every topic") { query.groups = []; query.groupsFromInterests = false }
                        .font(LokiFont.uiBold(15))
                } else {
                    Button("Clear filters", action: clear)
                        .font(LokiFont.uiBold(15))
                }
            }
        }
    }
}

/// Today's close split: the hardest one to call. A new one each day.
struct ContestedCard: View {
    let post: Post

    var body: some View {
        NavigationLink(value: post.id) {
            VStack(alignment: .leading, spacing: 8) {
                Text("MOST CONTESTED OF THE DAY")
                    .font(LokiFont.uiBold(12, relativeTo: .caption)).tracking(1.4)
                    .foregroundStyle(Color.lokiBrass)
                Text(post.title)
                    .font(LokiFont.serif(18, relativeTo: .title3)).foregroundStyle(Color.lokiInk)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                SplitBar(sound: post.soundCount, unsound: post.unsoundCount)
                Text("Readers are split. Read it and decide.")
                    .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .lokiSurface(radius: 16, interactive: true, rim: .lokiBrass)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

/// Sound against not sound, as one bar.
struct SplitBar: View {
    let sound: Int
    let unsound: Int

    var body: some View {
        let total = max(sound + unsound, 1)
        VStack(alignment: .leading, spacing: 4) {
            GeometryReader { g in
                HStack(spacing: 2) {
                    Capsule().fill(Color.lokiGreen).frame(width: max(4, g.size.width * CGFloat(sound) / CGFloat(total)))
                    Capsule().fill(Color.lokiWarn)
                }
            }
            .frame(height: 8)
            HStack {
                Text("\(sound) sound").foregroundStyle(Color.lokiGreen)
                Spacer()
                Text("\(unsound) not sound").foregroundStyle(Color.lokiWarn)
            }
            .font(LokiFont.ui(12, relativeTo: .caption))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(sound) sound, \(unsound) not sound")
    }
}

/// "Show 15 more" at the bottom of a list, so lists never scroll forever.
struct ShowMore: View {
    @Binding var shown: Int
    let total: Int
    let page: Int

    var body: some View {
        if total > shown {
            VStack(spacing: 6) {
                Button {
                    shown += page
                } label: {
                    Text("Show \(min(page, total - shown)) more")
                        .font(LokiFont.uiBold(15))
                        .frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glass)
                Text("Showing \(shown) of \(total)")
                    .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
            }
            .padding(.top, 4)
        }
    }
}

/// One post in a list.
struct PostCard: View {
    let post: Post

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline) {
                Text((post.kind == .bill ? "Bill · " : "") + post.category)
                    .font(LokiFont.uiBold(12, relativeTo: .caption))
                    .tracking(0.8)
                    .textCase(.uppercase)
                    .foregroundStyle(Color.lokiMuted)
                    .lineLimit(1)
                Spacer(minLength: 8)
                if let views = post.viewCount, post.isMine {
                    Label("\(views)", systemImage: "eye")
                        .font(LokiFont.ui(12, relativeTo: .caption))
                        .foregroundStyle(Color.lokiMuted)
                        .accessibilityLabel("\(views) views")
                }
                if post.totalVotes > 0 {
                    Text("\(post.soundCount) sound")
                        .font(LokiFont.ui(12, relativeTo: .caption))
                        .foregroundStyle(Color.lokiMuted)
                }
            }
            Text(post.title)
                .font(LokiFont.serifBold(19, relativeTo: .headline))
                .foregroundStyle(Color.lokiInk)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Text(post.thesis)
                .font(LokiFont.serif(15, relativeTo: .subheadline))
                .foregroundStyle(Color.lokiInk.opacity(0.85))
                .lineLimit(3)
                .multilineTextAlignment(.leading)
            BadgeRow(post: post, interactive: false)
            Text("\(post.byline) · \(post.createdAt.formatted(date: .abbreviated, time: .omitted))")
                .font(LokiFont.ui(12, relativeTo: .caption))
                .foregroundStyle(Color.lokiMuted)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lokiSurface(interactive: true)
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the full \(post.kind.label.lowercased())")
    }
}

extension Theodore {
    /// A few related words for a Library search, made by Apple's on-device model only, so the
    /// search never leaves this iPhone. Empty if the model can't help.
    static func searchTerms(for query: String) async throws -> [String] {
        let session = Theodore.session("""
        You help people search a library of legal arguments and bills. Given a search, list \
        related words and short phrases someone might have written instead: synonyms, the legal \
        term for an everyday word, and the everyday word for a legal term. Never explain.
        """, onDevice: true)
        let prompt = """
        Search: \(String(query.prefix(120)))
        Reply with up to 8 related words or short phrases, separated by commas, and nothing else.
        """
        let reply = try await offMain {
            try await session.respond(to: prompt, options: GenerationOptions(sampling: .greedy, maximumResponseTokens: 60)).content
        }
        let original = query.lowercased()
        var seen = Set<String>()
        return reply
            .split(whereSeparator: { ",\n;".contains($0) })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)).lowercased() }
            .filter { $0.count >= 3 && $0.count <= 40 && $0 != original && seen.insert($0).inserted }
            .prefix(8)
            .map { $0 }
    }
}
