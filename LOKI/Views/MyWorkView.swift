import SwiftUI

/// Your posts, and the draft you're working on.
struct MyWorkView: View {
    @Environment(Library.self) private var library
    let onKeepWriting: () -> Void
    let onStartDraft: (Idea) -> Void

    @State private var draft = DraftStore.load()
    @State private var query = ""
    @State private var shown = 10

    private var soundVotes: Int { library.mine.reduce(0) { $0 + $1.soundCount } }
    private var views: Int { library.mine.reduce(0) { $0 + ($1.viewCount ?? 0) } }

    /// Posts with new markups first, then newest.
    private var myPosts: [Post] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        return library.mine
            .filter { q.isEmpty || [$0.title, $0.thesis, $0.category, $0.lawName].contains { $0.lowercased().contains(q) } }
            .sorted { a, b in
                let na = (a.openMarkupCount ?? 0) > 0, nb = (b.openMarkupCount ?? 0) > 0
                return na != nb ? na : a.createdAt > b.createdAt
            }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if !draft.isEmpty {
              VStack(alignment: .leading, spacing: 8) {
                SectionLabel(text: "Drafts", centered: true)
                Button(action: onKeepWriting) {
                    HStack(spacing: 12) {
                        Image(systemName: "pencil.line").foregroundStyle(Color.lokiMuted).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Keep writing").font(LokiFont.uiBold(15)).foregroundStyle(Color.lokiInk)
                            Text(draft.title.isEmpty ? "Untitled \(draft.kind.label.lowercased())" : draft.title)
                                .font(LokiFont.serif(15)).foregroundStyle(Color.lokiInk.opacity(0.85)).lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Color.lokiMuted)
                    }
                    .padding(14)
                    .lokiSurface(radius: 16, interactive: true)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Your draft is saved on this iPhone only")
              }
            }

            postsSection

            IdeasSection(onStartDraft: onStartDraft)
        }
        .onAppear { draft = DraftStore.load() }
        .onChange(of: query) { shown = 10 }
    }

    // MARK: Your posts: one card, a page at a time

    @ViewBuilder private var postsSection: some View {
        VStack(alignment: .center, spacing: 8) {
            SectionLabel(text: "Your posts", centered: true)
            if !library.mine.isEmpty {
                Text("\(library.mine.count) \(library.mine.count == 1 ? "post" : "posts") · \(views) \(views == 1 ? "view" : "views") · \(soundVotes) sound \(soundVotes == 1 ? "vote" : "votes")")
                    .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        if !library.loaded {
            ProgressView().tint(Color.lokiMuted).frame(maxWidth: .infinity).padding(.vertical, 30)
        } else if library.mine.isEmpty {
            Text("Nothing posted yet. Your arguments and bills will gather here, with the markups readers leave on them.")
                .font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            let posts = myPosts
            if library.mine.count > 10 {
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
                .lokiSurface(radius: 16)
                ShowMore(shown: $shown, total: posts.count, page: 10)
            }
        }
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
                if let n = post.openMarkupCount, n > 0 {
                    Text("\(n) new markup\(n == 1 ? "" : "s") to read")
                        .font(LokiFont.uiBold(13, relativeTo: .footnote))
                        .foregroundStyle(Color.lokiAccent)
                }
                Text(details)
                    .font(LokiFont.ui(12, relativeTo: .caption))
                    .foregroundStyle(Color.lokiMuted)
                    .lineLimit(2)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Color.lokiMuted)
        }
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var details: String {
        var parts = [post.kind == .bill ? "Bill" : "Argument"]
        if post.unpublished { parts.append("Taken down") } else if post.inProgress { parts.append("In progress") }
        parts.append("\(post.viewCount ?? 0) \((post.viewCount ?? 0) == 1 ? "view" : "views")")
        parts.append("\(post.soundCount) sound")
        return parts.joined(separator: " · ")
    }
}
