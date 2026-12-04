import SwiftUI

/// Your posts, and the draft you're working on.
struct MyWorkView: View {
    @Environment(Library.self) private var library
    let onKeepWriting: () -> Void
    let onStartDraft: (Idea) -> Void

    @State private var draft = DraftStore.load()
    @State private var query = ""
    @State private var filter: Filter?
    @State private var sort: Sort = .newest
    @State private var shown = 10

    enum Filter: String, CaseIterable, Identifiable {
        case arguments = "Arguments", bills = "Bills", inProgress = "In progress", hidden = "Taken down"
        var id: String { rawValue }
        func matches(_ p: Post) -> Bool {
            switch self {
            case .arguments: p.kind != .bill
            case .bills: p.kind == .bill
            case .inProgress: p.inProgress
            case .hidden: p.unpublished
            }
        }
    }

    enum Sort: String, CaseIterable, Identifiable {
        case newest = "Newest", edited = "Recently edited", sound = "Most sound votes", views = "Most views"
        var id: String { rawValue }
    }

    private var soundVotes: Int { library.mine.reduce(0) { $0 + $1.soundCount } }
    private var views: Int { library.mine.reduce(0) { $0 + ($1.viewCount ?? 0) } }

    private var myPosts: [Post] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        var list = library.mine.filter { p in
            (filter?.matches(p) ?? true) &&
            (q.isEmpty || [p.title, p.thesis, p.category, p.lawName].contains { $0.lowercased().contains(q) })
        }
        switch sort {
        case .newest: list.sort { $0.createdAt > $1.createdAt }
        case .edited: list.sort { $0.updatedAt > $1.updatedAt }
        case .sound: list.sort { ($0.soundCount, $0.createdAt) > ($1.soundCount, $1.createdAt) }
        case .views: list.sort { ($0.viewCount ?? 0, $0.createdAt) > ($1.viewCount ?? 0, $1.createdAt) }
        }
        return list
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !draft.isEmpty {
                Card {
                    SectionLabel(text: "Draft in progress")
                    Text(draft.title.isEmpty ? "Untitled \(draft.kind.label.lowercased())" : draft.title)
                        .font(LokiFont.serifBold(18))
                        .foregroundStyle(Color.lokiInk)
                    Text("Saved on this iPhone only.")
                        .font(LokiFont.ui(13, relativeTo: .footnote))
                        .foregroundStyle(Color.lokiMuted)
                    PrimaryButton(title: "Keep writing", action: onKeepWriting)
                }
            }

            IdeasSection(onStartDraft: onStartDraft)

            let marked = library.mine.filter { ($0.openMarkupCount ?? 0) > 0 }
            if !marked.isEmpty {
                Card {
                    SectionLabel(text: "New markups for you")
                    ForEach(marked.prefix(5)) { post in
                        NavigationLink(value: post.id) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(post.openMarkupCount ?? 0) new markup\((post.openMarkupCount ?? 0) == 1 ? "" : "s")")
                                        .font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiInk)
                                    Text(post.title)
                                        .font(LokiFont.serif(15)).foregroundStyle(Color.lokiInk.opacity(0.85))
                                        .lineLimit(2).multilineTextAlignment(.leading)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Color.lokiMuted)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    if marked.count > 5 {
                        Text("And \(marked.count - 5) more below.")
                            .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                    }
                    Text("Open the post, then Open the marked-up copy.")
                        .font(LokiFont.ui(12, relativeTo: .caption))
                        .foregroundStyle(Color.lokiMuted)
                }
            }

            if !library.mine.isEmpty {
                HStack(spacing: 0) {
                    stat("\(library.mine.count)", library.mine.count == 1 ? "Post" : "Posts")
                    stat("\(views)", views == 1 ? "View" : "Views")
                    stat("\(soundVotes)", soundVotes == 1 ? "Sound vote" : "Sound votes")
                }
                .padding(.vertical, 4)
            }

            if !library.loaded {
                ProgressView().tint(Color.lokiMuted).frame(maxWidth: .infinity).padding(.vertical, 30)
            } else if library.mine.isEmpty {
                Card {
                    SectionLabel(text: "Nothing posted yet")
                    Text("Your arguments and bills will gather here, along with the markups others leave on them.")
                        .font(LokiFont.serif(17))
                        .foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                postsList
            }
        }
        .onAppear { draft = DraftStore.load() }
        .onChange(of: query) { shown = 10 }
        .onChange(of: filter) { shown = 10 }
        .onChange(of: sort) { shown = 10 }
    }

    // MARK: Your posts, compact, a page at a time

    @ViewBuilder private var postsList: some View {
        let posts = myPosts
        SectionLabel(text: "Your posts")
        if library.mine.count > 5 {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Color.lokiMuted).accessibilityHidden(true)
                TextField("Search your posts", text: $query)
                    .font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
                    .autocorrectionDisabled()
                if !query.isEmpty {
                    Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .foregroundStyle(Color.lokiMuted).accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 40)
            .lokiGlass(Capsule())
        }
        HStack(spacing: 8) {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(Filter.allCases) { f in
                        Button { filter = filter == f ? nil : f } label: {
                            Text(f.rawValue)
                                .font(LokiFont.ui(13))
                                .padding(.horizontal, 12)
                                .frame(minHeight: 32)
                                .foregroundStyle(filter == f ? Color.lokiAccentInk : Color.lokiInk)
                                .lokiChip(selected: filter == f)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(filter == f ? .isSelected : [])
                    }
                }
            }
            .scrollIndicators(.hidden)
            Menu {
                Picker("Sort", selection: $sort) {
                    ForEach(Sort.allCases) { Text($0.rawValue).tag($0) }
                }
            } label: {
                Image(systemName: "arrow.up.arrow.down").frame(width: 40, height: 30)
            }
            .buttonStyle(.glass)
            .accessibilityLabel("Sort: \(sort.rawValue)")
        }
        if posts.isEmpty {
            Text("Nothing matches.")
                .font(LokiFont.serif(16)).foregroundStyle(Color.lokiMuted)
                .frame(maxWidth: .infinity).padding(.vertical, 12)
        } else {
            VStack(spacing: 0) {
                ForEach(Array(posts.prefix(shown).enumerated()), id: \.element.id) { index, post in
                    if index > 0 { Divider().overlay(Color.lokiLine) }
                    NavigationLink(value: post.id) { WorkRow(post: post) }
                        .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .lokiSurface()
            ShowMore(shown: $shown, total: posts.count, page: 10)
        }
    }

    private func stat(_ number: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(number)
                .font(LokiFont.display(28, relativeTo: .title))
                .foregroundStyle(Color.lokiInk)
            Text(label)
                .font(LokiFont.ui(12, relativeTo: .caption))
                .foregroundStyle(Color.lokiMuted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// One of your posts, in one or two lines.
private struct WorkRow: View {
    let post: Post

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(post.title)
                    .font(LokiFont.serifBold(16))
                    .foregroundStyle(Color.lokiInk)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 6) {
                    Text(post.kind == .bill ? "Bill" : "Argument")
                    if post.inProgress { Text("· In progress") }
                    if post.unpublished { Text("· Taken down").foregroundStyle(Color.lokiWarn) }
                    Text("· \(post.createdAt.formatted(date: .abbreviated, time: .omitted))")
                }
                .font(LokiFont.ui(12, relativeTo: .caption))
                .foregroundStyle(Color.lokiMuted)
                .lineLimit(1)
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 3) {
                if let n = post.openMarkupCount, n > 0 {
                    Text("\(n) new")
                        .font(LokiFont.uiBold(11, relativeTo: .caption2))
                        .foregroundStyle(Color.lokiAccentInk)
                        .padding(.horizontal, 7).padding(.vertical, 2)
                        .background(Color.lokiAccent, in: Capsule())
                }
                Text("\(post.soundCount) sound · \(post.viewCount ?? 0) views")
                    .font(LokiFont.ui(11, relativeTo: .caption2))
                    .foregroundStyle(Color.lokiMuted)
            }
            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Color.lokiMuted)
        }
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
