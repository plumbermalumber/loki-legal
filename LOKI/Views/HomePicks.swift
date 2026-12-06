import SwiftUI

/// Home: one of this week's most sound posts. A different one each time LOKI opens.
/// Tapping it opens the full list, which can be sorted by topic.
struct SoundWeekCard: View {
    let post: Post
    let votes: Int
    var openList: () -> Void

    var body: some View {
        Button(action: openList) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("MOST SOUND THIS WEEK")
                        .font(LokiFont.uiBold(12, relativeTo: .caption)).tracking(1.4)
                        .foregroundStyle(Color.lokiBrass)
                    Spacer()
                    HStack(spacing: 3) {
                        Text("See all")
                        Image(systemName: "chevron.right")
                    }
                    .font(LokiFont.uiBold(12, relativeTo: .caption))
                    .foregroundStyle(Color.lokiAccent)
                }
                Text(post.title)
                    .font(LokiFont.serif(18, relativeTo: .title3)).foregroundStyle(Color.lokiInk)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Text("\(post.byline) · \(votes) found it sound this week · \(post.category)")
                    .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .lokiSurface(radius: 16, interactive: true, rim: .lokiBrass)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows all of this week's most sound posts")
    }
}

/// Every post with the most "sound" votes in the last 7 days, sorted by topic if you like.
struct SoundWeekView: View {
    var onOpen: (UUID) -> Void
    @Environment(Library.self) private var library
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    enum Filter: Hashable { case all, mine, area(String), topic(String) }
    @State private var filter: Filter = .all
    @State private var shown = LibraryView.pageSize

    private var interests: [String] { model.profile?.interests ?? [] }

    struct Row: Identifiable {
        let rank: Int
        let post: Post
        let sound: Int
        var id: UUID { post.id }
    }

    private var rows: [Row] {
        library.soundWeek.compactMap { s in library.post(s.id).map { Row(rank: 0, post: $0, sound: s.sound) } }
    }

    private func keep(_ p: Post) -> Bool {
        switch filter {
        case .all: true
        case .mine: Legal.matches(interests, category: p.category)
        case .area(let g): p.group == g
        case .topic(let t): p.category == t
        }
    }

    var body: some View {
        let list = rows.filter { keep($0.post) }.enumerated().map { Row(rank: $0.offset + 1, post: $0.element.post, sound: $0.element.sound) }
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("The posts members found sound most often in the last 7 days. Counted votes only.")
                        .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                    filters(rows.map(\.post))
                    if list.isEmpty {
                        Text(rows.isEmpty ? "No votes yet this week." : "Nothing in this topic this week.")
                            .font(LokiFont.serif(16)).foregroundStyle(Color.lokiMuted)
                            .frame(maxWidth: .infinity).padding(.vertical, 30)
                    }
                    LazyVStack(spacing: 12) {
                        ForEach(list.prefix(shown)) { row in
                            Button { onOpen(row.post.id) } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("#\(row.rank) · \(row.sound) sound this week")
                                        .font(LokiFont.uiBold(12, relativeTo: .caption)).foregroundStyle(Color.lokiOK)
                                    PostCard(post: row.post)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    ShowMore(shown: $shown, total: list.count, page: LibraryView.pageSize)
                }
                .padding(20)
            }
            .lokiBackdrop()
            .navigationTitle("Most sound this week")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .onChange(of: filter) { shown = LibraryView.pageSize }
    }

    /// All, My interests, then each area of law; pick an area to narrow to one topic in it.
    private func filters(_ posts: [Post]) -> some View {
        let areas = Legal.groups.map(\.name).filter { g in posts.contains { $0.group == g } }
        let area: String? = {
            switch filter {
            case .area(let g): g
            case .topic(let t): Legal.group(of: t)
            default: nil
            }
        }()
        return VStack(alignment: .leading, spacing: 8) {
            WrapLayout(spacing: 8) {
                chip("All", on: filter == .all) { filter = .all }
                if !interests.isEmpty { chip("My interests", on: filter == .mine) { filter = .mine } }
                ForEach(areas, id: \.self) { g in
                    chip(g, on: area == g) { filter = .area(g) }
                }
            }
            if let area {
                let topics = Legal.groups.first { $0.name == area }?.categories.filter { c in posts.contains { $0.category == c } } ?? []
                if topics.count > 1 {
                    WrapLayout(spacing: 6) {
                        ForEach(topics, id: \.self) { t in
                            chip(t, on: filter == .topic(t), small: true) { filter = filter == .topic(t) ? .area(area) : .topic(t) }
                        }
                    }
                }
            }
        }
    }

    private func chip(_ title: String, on: Bool, small: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(LokiFont.ui(small ? 13 : 14))
                .padding(.horizontal, small ? 10 : 12).padding(.vertical, small ? 6 : 8)
                .frame(minHeight: small ? 32 : 36)
                .foregroundStyle(on ? Color.lokiAccent : Color.lokiInk)
                .lokiChip(selected: on)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// The title at the top of For you, Saved and Trends: centered under the menu, like the menu itself.
struct PageHeading<Trailing: View>: View {
    let title: String
    let note: String
    var symbol: String = ""
    @ViewBuilder var trailing: Trailing

    // Same shape, height and spot as the Library's search bar, so swiping between pages feels steady.
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                Text(title)
                    .font(LokiFont.serif(17))
                    .foregroundStyle(Color.lokiInk)
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: 8) {
                    if !symbol.isEmpty {
                        Image(systemName: symbol).foregroundStyle(Color.lokiMuted).accessibilityHidden(true)
                    }
                    Spacer(minLength: 8)
                    trailing
                }
            }
            .padding(.leading, 14).padding(.trailing, 4)
            .frame(minHeight: 44)
            .lokiGlass(Capsule())
            Text(note)
                .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 14)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A search bar shaped like the Library's, for searching within one page (Saved, Trends).
struct PageSearch: View {
    @Binding var text: String
    let prompt: String
    let note: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Text sits in the middle; the glass and the clear button stay at the edges.
            TextField(prompt, text: $text, prompt: Text(prompt).foregroundStyle(Color.lokiMuted))
                .font(LokiFont.serif(17))
                .foregroundStyle(Color.lokiInk)
                .multilineTextAlignment(.center)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .padding(.horizontal, 40)
                .overlay(alignment: .leading) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Color.lokiMuted)
                        .padding(.leading, 14).accessibilityHidden(true)
                }
                .overlay(alignment: .trailing) {
                    if !text.isEmpty {
                        Button { text = "" } label: { Image(systemName: "xmark.circle.fill") }
                            .foregroundStyle(Color.lokiMuted)
                            .padding(.trailing, 12)
                            .accessibilityLabel("Clear search")
                    }
                }
            .frame(minHeight: 44)
            .lokiGlass(Capsule())
            Text(note)
                .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 14)
        }
    }
}

extension PageHeading where Trailing == EmptyView {
    init(title: String, note: String, symbol: String = "") {
        self.init(title: title, note: note, symbol: symbol) { EmptyView() }
    }
}
