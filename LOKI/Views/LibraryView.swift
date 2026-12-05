import SwiftUI

/// Browse, search, filter and sort everyone's arguments and bills.
///
/// It opens on the Argument of the day with nothing chosen. Picking a topic, Arguments or Bills,
/// searching, or sorting shows matching posts, a page at a time (no endless scrolling).
/// Tapping LOKI or Home clears everything and brings the Argument of the day back.
struct LibraryView: View {
    @Environment(Library.self) private var library
    /// Changes each time LOKI or Home is tapped.
    var resetToken = 0
    var onOpen: (UUID) -> Void = { _ in }
    var onChallengeMe: () -> Void = {}

    enum TypeFilter: String, CaseIterable, Identifiable {
        case arguments = "Arguments", bills = "Bills"
        var id: String { rawValue }
    }

    static let pageSize = 15

    enum Sort: String, CaseIterable, Identifiable {
        case newest = "Newest"
        case mostSound = "Most sound votes"
        case recentlyEdited = "Recently edited"
        case mostRefined = "Most refined"
        case verified = "Community verified only"
        var id: String { rawValue }
    }

    @State private var query = ""
    @State private var group: String?
    @State private var type: TypeFilter?
    @State private var sort: Sort = .newest
    @State private var shown = LibraryView.pageSize

    private var filtering: Bool { !query.isEmpty || group != nil || type != nil || sort != .newest }

    private var results: [Post] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        var list = library.posts.filter { p in
            (group == nil || p.group == group) &&
            (type == nil || (type == .bills) == (p.kind == .bill)) &&
            (q.isEmpty || [p.title, p.thesis, p.category, p.lawName, p.jurisdictionPlace, p.authorName ?? ""]
                .contains { $0.lowercased().contains(q) })
        }
        switch sort {
        case .newest: list.sort { $0.createdAt > $1.createdAt }
        case .mostSound: list.sort { ($0.soundCount, $0.createdAt) > ($1.soundCount, $1.createdAt) }
        case .recentlyEdited: list.sort { $0.updatedAt > $1.updatedAt }
        case .mostRefined: list.sort { $0.refineScore > $1.refineScore }
        case .verified:
            list = list.filter(\.communityVerified)
            list.sort { $0.soundCount > $1.soundCount }
        }
        return list
    }

    /// The most refined post edited in the last day; if none, the most refined overall.
    private var refinedToday: (post: Post, today: Bool)? {
        let taken = [library.argumentOfTheDay, library.contested]
        let pool = library.posts.filter { $0.refineScore > 0 && !taken.contains($0.id) }
        let dayAgo = Date().addingTimeInterval(-86_400)
        if let p = pool.filter({ $0.updatedAt > dayAgo }).max(by: { $0.refineScore < $1.refineScore }) { return (p, true) }
        if let p = pool.max(by: { $0.refineScore < $1.refineScore }) { return (p, false) }
        return nil
    }

    var body: some View {
        let results = filtering ? self.results : []
        VStack(spacing: 14) {
            searchField
            if hasFilters { filterSummary }
            discoverRow

            if let error = library.error {
                ErrorLine(text: error)
            }

            if !library.loaded {
                ProgressView().tint(Color.lokiMuted).padding(.vertical, 40)
            } else if !filtering {
                home
            } else if results.isEmpty {
                emptyState
            } else {
                Text("\(results.count) \(results.count == 1 ? "match" : "matches")")
                    .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                LazyVStack(spacing: 12) {
                    ForEach(results.prefix(shown)) { post in
                        NavigationLink(value: post.id) { PostCard(post: post) }
                            .buttonStyle(.plain)
                    }
                }
                ShowMore(shown: $shown, total: results.count, page: Self.pageSize)
            }
        }
        .onChange(of: resetToken) { clear() }
        .onChange(of: query) { shown = Self.pageSize }
        .onChange(of: group) { shown = Self.pageSize }
        .onChange(of: type) { shown = Self.pageSize }
        .onChange(of: sort) { shown = Self.pageSize }
        .sensoryFeedback(.selection, trigger: group)
        .sensoryFeedback(.selection, trigger: type)
    }

    /// Three picks, nothing else, until someone searches or filters.
    @ViewBuilder private var home: some View {
        if let id = library.argumentOfTheDay, let today = library.post(id) {
            ArgumentOfTheDayCard(post: today)
        }
        if let id = library.contested, id != library.argumentOfTheDay, let split = library.post(id) {
            ContestedCard(post: split)
        }
        if let pick = refinedToday {
            RefinedCard(post: pick.post, today: pick.today)
        }
        if library.posts.isEmpty { emptyState }
    }

    /// Surprise me and Challenge me: quiet text buttons, not more ovals.
    private var discoverRow: some View {
        HStack(spacing: 0) {
            Button {
                let pool = filtering ? results : library.posts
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
        .font(LokiFont.uiBold(15))
        .foregroundStyle(Color.lokiInk)
        .buttonStyle(.plain)
        .disabled(library.posts.isEmpty)
    }

    private var hasFilters: Bool { group != nil || type != nil || sort != .newest }

    private func clear() {
        query = ""; group = nil; type = nil; sort = .newest
        shown = Self.pageSize
    }

    /// One quiet line under the search bar saying what's filtered, with a way out.
    private var filterSummary: some View {
        HStack(spacing: 8) {
            Image(systemName: "line.3.horizontal.decrease").foregroundStyle(Color.lokiMuted).accessibilityHidden(true)
            Text([type?.rawValue, group, sort == .newest ? nil : sort.rawValue].compactMap { $0 }.joined(separator: " · "))
                .font(LokiFont.ui(14)).foregroundStyle(Color.lokiInk).lineLimit(1)
            Spacer(minLength: 8)
            Button("Clear") { group = nil; type = nil; sort = .newest }
                .font(LokiFont.uiBold(14))
        }
        .padding(.horizontal, 6)
    }

    /// Type, topic and sort, tucked into the search bar.
    private var filterMenu: some View {
        Menu {
            Picker("Show", selection: $type) {
                Text("Arguments and bills").tag(TypeFilter?.none)
                ForEach(TypeFilter.allCases) { Text($0.rawValue).tag(Optional($0)) }
            }
            Menu("Topic: \(group ?? "All")") {
                Picker("Topic", selection: $group) {
                    Text("All topics").tag(String?.none)
                    ForEach(Legal.groups.map { $0.name }, id: \.self) { Text($0).tag(Optional($0)) }
                }
            }
            Menu("Sort: \(sort.rawValue)") {
                Picker("Sort", selection: $sort) {
                    ForEach(Sort.allCases) { Text($0.rawValue).tag($0) }
                }
            }
        } label: {
            Image(systemName: hasFilters ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                .font(.system(size: 20))
                .foregroundStyle(hasFilters ? Color.lokiAccent : Color.lokiMuted)
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(hasFilters ? "Filters on" : "Filter and sort")
    }

    // MARK: Pieces

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(Color.lokiMuted).accessibilityHidden(true)
            TextField("Search", text: $query, prompt: Text("Search arguments and bills").foregroundStyle(Color.lokiMuted))
                .font(LokiFont.serif(17))
                .foregroundStyle(Color.lokiInk)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !query.isEmpty {
                Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }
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
                Text("Nothing fits those filters.")
                    .font(LokiFont.serif(17)).foregroundStyle(Color.lokiInk)
                Button("Clear filters", action: clear)
                    .font(LokiFont.uiBold(15))
            }
        }
    }
}

/// This week's most evenly split post: the hardest one to call.
struct ContestedCard: View {
    let post: Post

    var body: some View {
        NavigationLink(value: post.id) {
            VStack(alignment: .leading, spacing: 8) {
                Text("MOST CONTESTED THIS WEEK")
                    .font(LokiFont.uiBold(12, relativeTo: .caption)).tracking(1.4)
                    .foregroundStyle(Color.lokiBrass)
                Text(post.title)
                    .font(LokiFont.display(22, relativeTo: .title3)).foregroundStyle(Color.lokiInk)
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
                    Capsule().fill(Color.lokiOK).frame(width: max(4, g.size.width * CGFloat(sound) / CGFloat(total)))
                    Capsule().fill(Color.lokiWarn)
                }
            }
            .frame(height: 8)
            HStack {
                Text("\(sound) sound").foregroundStyle(Color.lokiOK)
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

/// The post the community improved most: today if anything was refined today.
private struct RefinedCard: View {
    let post: Post
    let today: Bool

    var body: some View {
        NavigationLink(value: post.id) {
            VStack(alignment: .leading, spacing: 8) {
                Text(today ? "MOST REFINED TODAY" : "MOST REFINED")
                    .font(LokiFont.uiBold(12, relativeTo: .caption)).tracking(1.4)
                    .foregroundStyle(Color.lokiBrass)
                Text(post.title)
                    .font(LokiFont.display(22, relativeTo: .title3)).foregroundStyle(Color.lokiInk)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Text("Version \(post.version) · \(post.acceptedMarkupCount + post.acceptedEditCount) community suggestions kept · \(post.soundCount) sound")
                    .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .lokiSurface(radius: 16, interactive: true, rim: .lokiBrass)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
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
