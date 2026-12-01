import SwiftUI

/// Browse, search, filter and sort everyone's arguments and bills.
struct LibraryView: View {
    @Environment(Library.self) private var library

    enum TypeFilter: String, CaseIterable, Identifiable {
        case all = "All", arguments = "Arguments", bills = "Bills"
        var id: String { rawValue }
    }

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
    @State private var type: TypeFilter = .all
    @State private var sort: Sort = .newest

    private var filtering: Bool { !query.isEmpty || group != nil || type != .all || sort != .newest }

    private var results: [Post] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        var list = library.posts.filter { p in
            (group == nil || p.group == group) &&
            (type == .all || (type == .bills) == (p.kind == .bill)) &&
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
        VStack(spacing: 14) {
            searchField
            groupChips
            HStack(spacing: 10) {
                Picker("Type", selection: $type) {
                    ForEach(TypeFilter.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                sortMenu
            }

            if !filtering, let id = library.argumentOfTheDay, let today = library.post(id) {
                ArgumentOfTheDayCard(post: today)
            }

            if !filtering && !refined.isEmpty {
                RefinedShelf(posts: refined)
            }

            if let error = library.error {
                ErrorLine(text: error)
            }

            if !library.loaded {
                ProgressView().tint(Color.lokiMuted).padding(.vertical, 40)
            } else if results.isEmpty {
                emptyState
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(results) { post in
                        NavigationLink(value: post.id) { PostCard(post: post) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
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
        .background(Color.lokiSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.lokiLine, lineWidth: 1))
    }

    private var groupChips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                chip("All", selected: group == nil) { group = nil }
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
                .background(selected ? Color.lokiAccent : Color.lokiSurface, in: Capsule())
                .overlay(Capsule().stroke(selected ? Color.clear : Color.lokiLine, lineWidth: 1))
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
                Button("Clear filters") { query = ""; group = nil; type = .all; sort = .newest }
                    .font(LokiFont.uiBold(15))
            }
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
        .background(Color.lokiSurface.opacity(0.7), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.lokiBrass.opacity(0.45), lineWidth: 1))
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
        .background(Color.lokiSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.lokiLine, lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the full \(post.kind.label.lowercased())")
    }
}
