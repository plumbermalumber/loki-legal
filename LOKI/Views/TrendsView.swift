import SwiftUI
import UniformTypeIdentifiers
import FoundationModels
import Supabase

/// Totals from public posts and counted votes. Never anyone's individual votes.
/// Plain counting on LOKI's server: no AI.
struct Trends: Decodable, Sendable {
    struct Topic: Decodable, Sendable, Identifiable {
        let category: String
        let posts: Int
        let newThisWeek: Int
        let sound: Int
        let unsound: Int
        var id: String { category }
        enum CodingKeys: String, CodingKey { case category, posts, sound, unsound, newThisWeek = "new_this_week" }
    }
    struct PostStat: Decodable, Sendable, Identifiable {
        let id: UUID
        let title: String
        let category: String
        let sound: Int
        let unsound: Int
    }
    struct Area: Identifiable {
        let name: String
        let posts: Int
        let sound: Int
        let unsound: Int
        let topics: [Topic]
        var id: String { name }
    }

    let generatedAt: String
    let posts: Int
    let bills: Int
    let votes: Int
    let newThisWeek: Int
    /// Members who posted or voted. Missing until the database has build 29's update.
    let people: Int?
    let topics: [Topic]
    let commonGround: [PostStat]
    let divided: [PostStat]

    enum CodingKeys: String, CodingKey {
        case posts, bills, votes, topics, divided, people
        case generatedAt = "generated_at", newThisWeek = "new_this_week", commonGround = "common_ground"
    }

    static func load() async throws -> Trends {
        try await supabase.rpc("trends").execute().value
    }

    /// Topics rolled up into LOKI's areas of law, busiest first.
    var groups: [Area] {
        Dictionary(grouping: topics) { Legal.group(of: $0.category) }
            .map { name, list in
                Area(name: name, posts: list.reduce(0) { $0 + $1.posts },
                      sound: list.reduce(0) { $0 + $1.sound }, unsound: list.reduce(0) { $0 + $1.unsound },
                      topics: list.sorted { $0.posts > $1.posts })
            }
            .sorted { ($0.posts, $0.name) > ($1.posts, $1.name) }
    }

}

/// The last Trends loaded, so the tab opens instantly. Fetched in the background when LOKI opens.
@MainActor
enum TrendsCache {
    static var last: Trends?
}

/// Theodore's reading of the numbers, with what he looked at.
struct TrendsRead: Sendable {
    let focus: String
    let question: String
    let text: String
}

extension Theodore {
    /// A short, neutral reading of the data it's given. Nothing else.
    static func readTrends(focus: String, data: String, question: String) async throws -> String {
        let session = Theodore.session("""
        You are Theodore, LOKI's helper, reading community totals. Use only the data given. Don't take \
        sides on any issue, don't guess at reasons you can't see, and keep it plain and short. If the \
        data is too thin to say much, say so.
        """)
        let ask = question.isEmpty
            ? "Where do members find common ground, where are they split, and what's one pattern worth noticing?"
            : question
        let prompt = """
        Looking at: \(focus)
        In under 150 words, answer: \(ask)

        Data:
        \(data)
        """
        return try await offMain { try await session.respond(to: prompt, options: GenerationOptions(temperature: 0.3, maximumResponseTokens: 320)).content }
    }
}

/// The Trends tab: public numbers for everyone.
struct TrendsView: View {
    var onOpen: (UUID) -> Void = { _ in }
    @Environment(Library.self) private var library
    @Environment(AppModel.self) private var model
    @State private var trends: Trends? = TrendsCache.last
    @State private var error: String?
    @State private var theodoreReady = false
    @State private var openAreas: Set<String> = []
    @State private var query = ""

    /// Matches the search: a title, a topic, or an area of law.
    private func hit(_ s: String...) -> Bool {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        return q.isEmpty || s.contains { $0.lowercased().contains(q) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            PageSearch(text: $query, prompt: "Search trends",
                       note: "Trends · what LOKI members write about, where they agree, and where they split. Counted from public posts and votes. No one's individual vote is ever shown.")
            ErrorLine(text: error)
            if let t = trends {
                totals(t)
                TheodoreTrendsCard(trends: t, ready: theodoreReady)
                list("Common ground", "80% or more found these sound, with at least 5 votes.", t.commonGround.filter { hit($0.title, $0.category, Legal.group(of: $0.category)) }, tint: .lokiGreen)
                list("Most divided", "The closest splits, with at least 5 votes.", t.divided.filter { hit($0.title, $0.category, Legal.group(of: $0.category)) }, tint: .lokiBrass)
                topics(t)
                Text("The numbers are counted by LOKI's server, not AI. Anything Theodore writes is labeled. Share a chart of Common ground or Most divided with the button by each one. You can turn this tab off in Settings, Display.")
                    .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
            } else if error == nil {
                ProgressView().tint(Color.lokiMuted).frame(maxWidth: .infinity).padding(.vertical, 40)
            }
        }
        .task {
            // Asking whether Theodore is available can be slow, so it's done off the main thread.
            theodoreReady = await Task.detached(priority: .utility) { Theodore.isReady }.value
        }
        .task { await load() }
    }

    private func load() async {
        do {
            let fresh = try await Trends.load()
            trends = fresh
            TrendsCache.last = fresh
            error = nil
        } catch {
            if trends == nil { self.error = "Trends couldn't load. If this keeps happening, the database needs the latest update." }
        }
    }

    private func totals(_ t: Trends) -> some View {
        HStack(spacing: 10) {
            tile(t.posts, "posts")
            tile(t.bills, "bills")
            tile(t.votes, "votes")
            // "Lokis": everyone who posted or voted (every member here is a Loki).
            if let people = t.people { tile(people, people == 1 ? "Loki" : "Lokis") } else { tile(t.topics.count, "topics") }
        }
    }

    private func tile(_ value: Int, _ label: String) -> some View {
        StatTile(value: value, label: label, tip: Self.tileTips[label.lowercased()] ?? "")
    }

    /// Tap a tile to see what it counts.
    static let tileTips: [String: String] = [
        "posts": "Arguments and bills that are public on LOKI right now. Hidden and unpublished posts aren't counted.",
        "bills": "Proposed bills, one subject each. They're counted in posts too.",
        "votes": "Sound and not sound votes that count. Votes from brand-new accounts or unchecked phones wait a while before they count.",
        "lokis": "Members who posted or voted. Everyone here is a Loki, known only by number. No one's votes are ever shown.",
        "loki": "Members who posted or voted. Everyone here is a Loki, known only by number. No one's votes are ever shown.",
        "topics": "Topics with at least one public post.",
    ]

    @ViewBuilder private func list(_ title: String, _ note: String, _ items: [Trends.PostStat], tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionLabel(text: title)
                if !items.isEmpty {
                    // Only this list, as a chart picture. Never the whole app's data.
                    let chart = TrendChart(title: title, note: note, items: Array(items.prefix(8)), good: tint == .lokiGreen)
                    ShareLink(item: chart, preview: SharePreview("LOKI · \(title)", image: Image(systemName: "chart.bar"))) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Color.lokiAccent)
                            .frame(width: 32, height: 32)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Share a chart of \(title)")
                }
            }
            Text(note).font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
            if items.isEmpty {
                Text(query.trimmingCharacters(in: .whitespaces).isEmpty ? "Not enough votes yet." : "Nothing here matches.").font(LokiFont.serif(15)).foregroundStyle(Color.lokiMuted)
            }
            ForEach(items) { p in
                Button { onOpen(p.id) } label: {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(p.title).font(LokiFont.serifBold(16)).foregroundStyle(Color.lokiInk)
                            .multilineTextAlignment(.leading)
                        TrendBar(sound: p.sound, unsound: p.unsound, tint: tint)
                        Text("\(p.category) · \(p.sound) sound · \(p.unsound) not sound")
                            .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .lokiSurface()
    }

    /// Each area of law, busiest first. Tap one to see its topics. Your interests are starred.
    private func topics(_ t: Trends) -> some View {
        let searching = !query.trimmingCharacters(in: .whitespaces).isEmpty
        let groups = t.groups.filter { g in hit(g.name) || g.topics.contains { hit($0.category) } }
        let most = max(groups.first?.posts ?? 1, 1)
        let interests = model.profile?.interests ?? []
        return VStack(alignment: .leading, spacing: 12) {
            SectionLabel(text: "Topics")
            Text("Posts in each area of law, and the share of votes that said sound. Tap an area to see its topics. ★ marks your interests.")
                .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
            if groups.isEmpty {
                Text("No area or topic matches that.").font(LokiFont.serif(15)).foregroundStyle(Color.lokiMuted)
            }
            ForEach(groups) { g in
                // While searching, areas open on their own to show the matching topics.
                let open = openAreas.contains(g.name) || (searching && !hit(g.name))
                VStack(alignment: .leading, spacing: 6) {
                    Button {
                        withAnimation(.smooth(duration: 0.25)) {
                            if open { openAreas.remove(g.name) } else { openAreas.insert(g.name) }
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text((interests.contains(g.name) ? "★ " : "") + g.name)
                                    .font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiInk)
                                Image(systemName: "chevron.down")
                                    .font(.caption2.weight(.semibold)).foregroundStyle(Color.lokiMuted)
                                    .rotationEffect(.degrees(open ? 180 : 0))
                                Spacer()
                                Text(share(g.sound, g.unsound)).font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                            }
                            bar(g.posts, of: most)
                            Text("\(g.posts) \(g.posts == 1 ? "post" : "posts")")
                                .font(LokiFont.ui(11, relativeTo: .caption2)).foregroundStyle(Color.lokiMuted)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityHint(open ? "Hides the topics" : "Shows the topics")
                    if open {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(g.topics.filter { !searching || hit(g.name) || hit($0.category) }) { topic in
                                HStack {
                                    Text((Legal.matches(interests, category: topic.category) ? "★ " : "") + topic.category)
                                        .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiInk)
                                    Spacer()
                                    Text("\(topic.posts) · \(share(topic.sound, topic.unsound))")
                                        .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                        .padding(.leading, 12)
                        .transition(.opacity)
                    }
                }
            }
        }
        .padding(14)
        .lokiSurface()
    }

    private func share(_ sound: Int, _ unsound: Int) -> String {
        let votes = sound + unsound
        return votes == 0 ? "no votes" : "\(Int((Double(sound) / Double(votes) * 100).rounded()))% sound"
    }

    private func bar(_ value: Int, of most: Int) -> some View {
        GeometryReader { geo in
            Capsule().fill(Color.lokiAccent.opacity(0.75))
                .frame(width: max(6, geo.size.width * CGFloat(value) / CGFloat(most)), height: 6)
        }
        .frame(height: 6)
    }
}

/// Ask Theodore about the numbers: you choose what he looks at, and can ask your own question.
/// Runs with Theodore's brain (usually on this iPhone). Labeled AI-written.
struct TheodoreTrendsCard: View {
    let trends: Trends
    let ready: Bool
    @Environment(Library.self) private var library
    @Environment(AppModel.self) private var model

    enum Focus: Hashable {
        case overall, agree, split, interests, area(String)
        var label: String {
            switch self {
            case .overall: "Everything"
            case .agree: "Common ground"
            case .split: "Splits"
            case .interests: "My interests"
            case .area(let g): g
            }
        }
    }

    @State private var open = false
    @State private var focus: Focus = .overall
    @State private var question = ""
    @State private var read: TrendsRead?
    @State private var working = false
    @State private var error: String?

    var body: some View {
        if open || read != nil {
            card
        } else {
            // Folded into one button until it's wanted.
            Button {
                withAnimation(.smooth(duration: 0.3)) { open = true }
            } label: {
                HStack(spacing: 8) {
                    Label { Text("Where do people overlap? Ask Theodore") } icon: { Mascot(who: .theodore, size: 22) }
                        .font(LokiFont.uiBold(14))
                    Text("AI").font(LokiFont.uiBold(10, relativeTo: .caption2))
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .overlay(Capsule().stroke(Color.lokiBrass, lineWidth: 1))
                        .foregroundStyle(Color.lokiBrass)
                }
                .frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.glass)
            .accessibilityHint("Uses AI. Opens choices for what Theodore reads.")
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label { Text("Ask Theodore about the numbers") } icon: { Mascot(who: .theodore, size: 22) }
                    .font(LokiFont.uiBold(15)).foregroundStyle(Color.lokiBrass)
                Spacer()
                Badge(label: "Uses AI", symbol: "✦", tint: .lokiBrass)
                Button {
                    withAnimation(.smooth(duration: 0.3)) { open = false; read = nil }
                } label: {
                    Image(systemName: "xmark").font(.footnote.weight(.semibold)).foregroundStyle(Color.lokiMuted)
                        .frame(width: 32, height: 32).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
            }
            if !ready {
                Text("Theodore needs Apple Intelligence or LOKI's private model (Settings, Theodore and AI apps). The numbers above don't use AI.")
                    .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("1. What should he look at?").font(LokiFont.uiBold(13, relativeTo: .footnote)).foregroundStyle(Color.lokiInk)
                WrapLayout(spacing: 6) {
                    ForEach(choices, id: \.self) { f in
                        Button { focus = f } label: {
                            Text(f.label)
                                .font(LokiFont.ui(13))
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .frame(minHeight: 32)
                                .foregroundStyle(focus == f ? Color.lokiAccent : Color.lokiInk)
                                .lokiChip(selected: focus == f)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(focus == f ? .isSelected : [])
                    }
                }
                Text("2. Anything specific? (optional)").font(LokiFont.uiBold(13, relativeTo: .footnote)).foregroundStyle(Color.lokiInk)
                LokiField(label: "Your question", text: $question,
                          prompt: "e.g. Which topics get the most agreement?", axis: .vertical, lines: 1...3)
                Text("He reads only \(summary(of: focus)). Titles and vote counts, nothing private.")
                    .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Button { ask() } label: {
                    HStack(spacing: 8) {
                        if working { ProgressView().tint(Color.lokiAccent) }
                        Text(working ? "Reading…" : "Ask Theodore").font(LokiFont.uiBold(15))
                    }
                    .frame(maxWidth: .infinity, minHeight: 34)
                }
                .lokiAction()
                .disabled(working)
                ErrorLine(text: error)
            }
            if let read {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Theodore's read").font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiBrass)
                        Spacer()
                        Badge(label: "AI-written", symbol: "✦", tint: .lokiBrass)
                    }
                    Text(read.text).font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                    Text("Looked at: \(read.focus). May be wrong; check the numbers.")
                        .font(LokiFont.ui(11, relativeTo: .caption2)).foregroundStyle(Color.lokiMuted)
                    ShareLink(item: "Theodore's read of LOKI Trends (AI-written, may be wrong)\nLooked at: \(read.focus)\n\n\(read.text)") {
                        Label("Share Theodore's read", systemImage: "square.and.arrow.up").font(LokiFont.ui(13))
                    }
                }
                .padding(12)
                .lokiSurface(radius: 12)
            }
        }
        .padding(14)
        .lokiSurface(rim: .lokiBrass)
    }

    private var interests: [String] { model.profile?.interests ?? [] }

    private var choices: [Focus] {
        var list: [Focus] = [.overall, .agree, .split]
        if !interests.isEmpty { list.append(.interests) }
        list += trends.groups.map { .area($0.name) }
        return list
    }

    private func summary(of f: Focus) -> String {
        switch f {
        case .overall: "the totals, every area of law, common ground and splits"
        case .agree: "the common ground list and how sound each area votes"
        case .split: "the most divided list"
        case .interests: "posts in your interests"
        case .area(let g): "posts in \(g)"
        }
    }

    private func line(_ title: String, _ category: String, _ s: Int, _ u: Int) -> String {
        "- \(title) [\(category)] \(s) sound / \(u) not"
    }

    /// Only the slice the member chose.
    private func data(for f: Focus) -> String {
        switch f {
        case .overall:
            let areas = trends.groups.map { "\($0.name): \($0.posts) posts, \($0.sound) sound / \($0.unsound) not" }
            return (["Totals: \(trends.posts) posts, \(trends.bills) bills, \(trends.votes) votes", "Areas:"] + areas
                    + ["Common ground:"] + trends.commonGround.map { line($0.title, $0.category, $0.sound, $0.unsound) }
                    + ["Most divided:"] + trends.divided.map { line($0.title, $0.category, $0.sound, $0.unsound) })
                .joined(separator: "\n")
        case .agree:
            let areas = trends.groups.map { "\($0.name): \($0.sound) sound / \($0.unsound) not" }
            return (["Common ground:"] + trends.commonGround.map { line($0.title, $0.category, $0.sound, $0.unsound) }
                    + ["Votes by area:"] + areas).joined(separator: "\n")
        case .split:
            return (["Most divided:"] + trends.divided.map { line($0.title, $0.category, $0.sound, $0.unsound) }).joined(separator: "\n")
        case .interests:
            return posts { Legal.matches(interests, category: $0.category) }
        case .area(let g):
            return posts { $0.group == g }
        }
    }

    /// From public posts in the Library: the most agreed and most split in that slice.
    private func posts(_ keep: (Post) -> Bool) -> String {
        let pool = library.posts.filter { keep($0) && !$0.hidden && !$0.unpublished }
        let voted = pool.filter { $0.totalVotes >= 3 }
        let agreed = voted.sorted { Double($0.soundCount) / Double($0.totalVotes) > Double($1.soundCount) / Double($1.totalVotes) }.prefix(8)
        let split = voted.sorted { abs($0.soundCount - $0.unsoundCount) * 1000 / $0.totalVotes < abs($1.soundCount - $1.unsoundCount) * 1000 / $1.totalVotes }.prefix(8)
        let byTopic = Dictionary(grouping: pool, by: \.category).map { "\($0.key): \($0.value.count) posts" }.sorted()
        return (["\(pool.count) posts, \(voted.count) with 3 or more votes.", "By topic:"] + byTopic
                + ["Most agreed:"] + agreed.map { line($0.title, $0.category, $0.soundCount, $0.unsoundCount) }
                + ["Most split:"] + split.map { line($0.title, $0.category, $0.soundCount, $0.unsoundCount) })
            .joined(separator: "\n")
    }

    private func ask() {
        let f = focus
        let q = question.trimmingCharacters(in: .whitespacesAndNewlines)
        let d = data(for: f)
        working = true
        error = nil
        Task {
            do {
                let text = try await Theodore.readTrends(focus: f.label, data: d, question: q)
                read = TrendsRead(focus: f.label, question: q, text: text)
            } catch {
                self.error = Theodore.friendly(error)
            }
            working = false
        }
    }
}

/// Sound against not sound, as one thin bar.
struct TrendBar: View {
    let sound: Int
    let unsound: Int
    var tint: Color = .lokiOK

    var body: some View {
        let total = max(sound + unsound, 1)
        GeometryReader { geo in
            HStack(spacing: 2) {
                Capsule().fill(tint).frame(width: max(2, (geo.size.width - 2) * CGFloat(sound) / CGFloat(total)))
                Capsule().fill(Color.lokiMuted.opacity(0.35))
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}


/// One Trends list as a picture to share: titles, a bar each, and the share that said sound.
/// Fixed parchment colors, so it reads the same anywhere it's posted.
struct TrendChart: Transferable {
    let title: String
    let note: String
    let items: [Trends.PostStat]
    let good: Bool

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { chart in
            await chart.png()
        }
        .suggestedFileName("LOKI Trends.png")
    }

    @MainActor func png() -> Data {
        let renderer = ImageRenderer(content: TrendChartView(chart: self))
        renderer.scale = 3
        return renderer.uiImage?.pngData() ?? Data()
    }
}

private struct TrendChartView: View {
    let chart: TrendChart
    private let ink = Color(red: 0.16, green: 0.15, blue: 0.12)
    private let muted = Color(red: 0.42, green: 0.39, blue: 0.33)
    private let paper = Color(red: 0.96, green: 0.93, blue: 0.87)
    private var bar: Color { chart.good ? Color(red: 0.24, green: 0.48, blue: 0.37) : Color(red: 0.60, green: 0.45, blue: 0.13) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("LOKI").font(LokiFont.display(26, fresh: false)).tracking(4).foregroundStyle(ink)
                Spacer()
                Text(Date().formatted(date: .abbreviated, time: .omitted)).font(.system(size: 12)).foregroundStyle(muted)
            }
            Text(chart.title.uppercased()).font(.system(size: 13, weight: .bold)).tracking(1.4).foregroundStyle(muted)
            Text(chart.note).font(.system(size: 12)).foregroundStyle(muted)
            ForEach(chart.items) { p in
                let total = max(p.sound + p.unsound, 1)
                let pct = Int((Double(p.sound) / Double(total) * 100).rounded())
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(p.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(ink).lineLimit(2)
                        Spacer(minLength: 8)
                        Text("\(pct)% sound").font(.system(size: 13, weight: .bold)).foregroundStyle(bar)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(muted.opacity(0.25))
                            Capsule().fill(bar).frame(width: max(4, geo.size.width * CGFloat(p.sound) / CGFloat(total)))
                        }
                    }
                    .frame(height: 8)
                    Text("\(p.category) · \(p.sound) sound · \(p.unsound) not sound").font(.system(size: 11)).foregroundStyle(muted)
                }
            }
            Text("Counted from public posts and votes on LOKI. No individual votes. Not AI.")
                .font(.system(size: 10)).foregroundStyle(muted)
        }
        .padding(24)
        .frame(width: 400)
        .background(paper)
    }
}

/// One of the totals under Trends. Looks the same as before; tap it for a short explanation.
private struct StatTile: View {
    let value: Int
    let label: String
    let tip: String
    @State private var showTip = false

    var body: some View {
        Button { showTip.toggle() } label: {
            VStack(spacing: 2) {
                Text(value.formatted()).font(LokiFont.serifBold(22)).foregroundStyle(Color.lokiInk)
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .contentTransition(.numericText())
                Text(label).font(LokiFont.ui(11, relativeTo: .caption2)).foregroundStyle(Color.lokiMuted)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 64)
            .lokiSurface(radius: 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showTip, arrowEdge: .bottom) {
            Text(tip)
                .font(LokiFont.ui(15))
                .foregroundStyle(Color.lokiInk)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: 240, alignment: .leading)
                .padding(14)
                .presentationCompactAdaptation(.popover)
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint(tip)
    }
}
