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

    private var refined: [Post] {
        Array(library.posts.filter { $0.refineScore > 0 }.sorted { $0.refineScore > $1.refineScore }.prefix(3))
    }

    var body: some View {
        let results = filtering ? self.results : []
        VStack(spacing: 14) {
            searchField
            groupChips
            HStack(spacing: 8) {
                typeChip(.arguments)
                typeChip(.bills)
                Spacer(minLength: 0)
                sortMenu
            }
            .sensoryFeedback(.selection, trigger: type)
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
                HStack {
                    Text("\(results.count) \(results.count == 1 ? "match" : "matches")")
                        .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                    Spacer()
                    Button("Clear", action: clear).font(LokiFont.uiBold(14))
                }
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
    }

    /// What shows before anything is chosen.
    @ViewBuilder private var home: some View {
        if let id = library.argumentOfTheDay, let today = library.post(id) {
            ArgumentOfTheDayCard(post: today)
        }
        if let id = library.contested, id != library.argumentOfTheDay, let split = library.post(id) {
            ContestedCard(post: split)
        }
        if !refined.isEmpty {
            RefinedShelf(posts: refined)
        }
        if library.posts.isEmpty {
            emptyState
        } else {
            Text("Pick a topic, Arguments or Bills, or search, to browse the library.")
                .font(LokiFont.ui(14, relativeTo: .footnote))
                .foregroundStyle(Color.lokiMuted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
        }
    }

    /// Surprise me (a random post that fits what's chosen) and Challenge me.
    private var discoverRow: some View {
        HStack(spacing: 10) {
            Button {
                let pool = filtering ? results : library.posts
                if let post = library.randomPost(from: pool) ?? pool.randomElement() { onOpen(post.id) }
            } label: {
                Label("Surprise me", systemImage: "shuffle")
                    .font(LokiFont.uiBold(14)).frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.glass)
            .accessibilityHint("Opens a random argument or bill that fits what you've chosen")
            Button(action: onChallengeMe) {
                Label("Challenge me", systemImage: "figure.fencing")
                    .font(LokiFont.uiBold(14)).frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.glass)
            .accessibilityHint("Pick something to argue against")
        }
        .disabled(library.posts.isEmpty)
    }

    private func clear() {
        query = ""; group = nil; type = nil; sort = .newest
        shown = Self.pageSize
    }

    private func typeChip(_ t: TypeFilter) -> some View {
        chip(t.rawValue, selected: type == t) { type = (type == t) ? nil : t }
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
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 44)
        .lokiGlass(Capsule())
    }

    private var groupChips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(Legal.groups.map { $0.name }, id: \.self) { name in
                    chip(name, selected: group == name) { group = (group == name) ? nil : name }
                }
            }
            .padding(.trailing, 24)
        }
        .scrollIndicators(.hidden)
        .mask {
            // Fade at the right edge hints that the row scrolls.
            LinearGradient(stops: [.init(color: .black, location: 0.85), .init(color: .clear, location: 1)],
                           startPoint: .leading, endPoint: .trailing)
        }
        .sensoryFeedback(.selection, trigger: group)
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(LokiFont.ui(14))
                .padding(.horizontal, 14)
                .frame(minHeight: 36)
                .foregroundStyle(selected ? Color.lokiAccentInk : Color.lokiInk)
                .lokiChip(selected: selected)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var sortMenu: some View {
        Menu {
            Picker("Sort", selection: $sort) {
                ForEach(Sort.allCases) { Text($0.rawValue).tag($0) }
            }
        } label: {
            Image(systemName: "arrow.up.arrow.down")
                .frame(width: 44, height: 32)
        }
        .buttonStyle(.glass)
        .accessibilityLabel("Sort: \(sort.rawValue)")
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
                    .foregroundStyle(Color.lokiAccent)
                Text(post.title)
                    .font(LokiFont.serifBold(19, relativeTo: .headline)).foregroundStyle(Color.lokiInk)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                SplitBar(sound: post.soundCount, unsound: post.unsoundCount)
                Text("Readers are split. Read it, vote, or argue against it.")
                    .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .lokiSurface(interactive: true, rim: .lokiAccent)
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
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

/// The top few arguments by community refinement.
private struct RefinedShelf: View {
    let posts: [Post]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionLabel(text: "Most refined")
                Badge(label: "Most refined", symbol: "?", tint: .lokiMuted)
                    .accessibilityLabel("What does Most refined mean?")
            }
            ForEach(Array(posts.enumerated()), id: \.element.id) { index, post in
                NavigationLink(value: post.id) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text("\(index + 1)")
                            .font(LokiFont.display(22, relativeTo: .title3))
                            .foregroundStyle(Color.lokiBrass)
                            .frame(width: 22)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(post.title)
                                .font(LokiFont.serifBold(16))
                                .foregroundStyle(Color.lokiInk)
                                .multilineTextAlignment(.leading)
                            Text("\(post.soundCount) sound · version \(post.version)")
                                .font(LokiFont.ui(12, relativeTo: .caption))
                                .foregroundStyle(Color.lokiMuted)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Color.lokiMuted)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .lokiSurface(rim: Color.lokiBrass)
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
