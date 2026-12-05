import SwiftUI
import UniformTypeIdentifiers
import FoundationModels
import Supabase

/// Totals from public posts and counted votes. Never anyone's individual votes.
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

    let generatedAt: String
    let posts: Int
    let bills: Int
    let votes: Int
    let newThisWeek: Int
    let topics: [Topic]
    let commonGround: [PostStat]
    let divided: [PostStat]

    enum CodingKeys: String, CodingKey {
        case posts, bills, votes, topics, divided
        case generatedAt = "generated_at", newThisWeek = "new_this_week", commonGround = "common_ground"
    }

    static func load() async throws -> Trends {
        try await supabase.rpc("trends").execute().value
    }

    /// Topics rolled up into LOKI's topic groups.
    var groups: [(name: String, posts: Int, sound: Int, unsound: Int)] {
        var g: [String: (Int, Int, Int)] = [:]
        for t in topics {
            let name = Legal.group(of: t.category)
            let old = g[name] ?? (0, 0, 0)
            g[name] = (old.0 + t.posts, old.1 + t.sound, old.2 + t.unsound)
        }
        return g.map { (name: $0.key, posts: $0.value.0, sound: $0.value.1, unsound: $0.value.2) }
            .sorted { ($0.posts, $0.name) > ($1.posts, $1.name) }
    }

    /// A spreadsheet-friendly copy of everything on the page.
    func csv(summary: String?) -> String {
        func q(_ s: String) -> String { "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
        var rows = ["LOKI Trends,\(q(generatedAt))",
                    "Totals from public posts and counted votes. No individual votes.",
                    "",
                    "Posts,Bills,Votes,New this week",
                    "\(posts),\(bills),\(votes),\(newThisWeek)",
                    "",
                    "Topic,Group,Posts,New this week,Sound votes,Not sound votes"]
        rows += topics.map { "\(q($0.category)),\(q(Legal.group(of: $0.category))),\($0.posts),\($0.newThisWeek),\($0.sound),\($0.unsound)" }
        rows += ["", "Common ground (80%+ sound, 5+ votes)", "Title,Topic,Sound,Not sound"]
        rows += commonGround.map { "\(q($0.title)),\(q($0.category)),\($0.sound),\($0.unsound)" }
        rows += ["", "Most divided (5+ votes)", "Title,Topic,Sound,Not sound"]
        rows += divided.map { "\(q($0.title)),\(q($0.category)),\($0.sound),\($0.unsound)" }
        if let summary { rows += ["", "Theodore's read (AI-written; may be wrong)", q(summary)] }
        return rows.joined(separator: "\n")
    }
}

extension Theodore {
    /// A short, neutral reading of the totals. Uses only the numbers and titles it's given.
    static func readTrends(_ t: Trends) async throws -> String {
        let session = Theodore.session("""
        You are Theodore, LOKI's helper, reading community totals. Use only the data given. Don't take \\
        sides on any issue, don't guess at reasons you can't see, and keep it plain and short.
        """)
        let agree = t.commonGround.map { "- \($0.title) [\($0.category)] \($0.sound) sound / \($0.unsound) not" }.joined(separator: "\n")
        let split = t.divided.map { "- \($0.title) [\($0.category)] \($0.sound) sound / \($0.unsound) not" }.joined(separator: "\n")
        let busy = t.groups.prefix(6).map { "\($0.name): \($0.posts) posts" }.joined(separator: ", ")
        let prompt = """
        In under 150 words: where members find common ground, where they are split, and one pattern \
        worth noticing across topics.

        Most posts by topic group: \(busy)
        Common ground:
        \(agree.isEmpty ? "(none yet)" : agree)
        Most divided:
        \(split.isEmpty ? "(none yet)" : split)
        """
        return try await offMain { try await session.respond(to: prompt, options: GenerationOptions(temperature: 0.3, maximumResponseTokens: 320)).content }
    }
}

/// The Trends tab.
struct TrendsView: View {
    var onOpen: (UUID) -> Void = { _ in }
    @State private var trends: Trends?
    @State private var error: String?
    @State private var summary: String?
    @State private var reading = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Trends").font(LokiFont.serifBold(26)).foregroundStyle(Color.lokiInk)
                Text("What the community writes about, agrees on and splits over. From public posts and counted votes, never anyone's individual vote.")
                    .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ErrorLine(text: error)
            if let t = trends {
                totals(t)
                theodore(t)
                list("Common ground", "80% or more found these sound, with at least 5 votes.", t.commonGround, tint: .lokiOK)
                list("Most divided", "The closest splits, with at least 5 votes.", t.divided, tint: .lokiBrass)
                topics(t)
                ShareLink(item: CSVFile(text: t.csv(summary: summary)),
                          preview: SharePreview("LOKI Trends.csv")) {
                    Label("Export the data (CSV)", systemImage: "square.and.arrow.up")
                        .font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glass)
                Text("Opens in Numbers, Excel or Google Sheets. You can turn this tab off in Settings, Display.")
                    .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
            } else if error == nil {
                ProgressView().tint(Color.lokiMuted).frame(maxWidth: .infinity).padding(.vertical, 40)
            }
        }
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        do { trends = try await Trends.load(); error = nil }
        catch { self.error = "Trends couldn't load. If this keeps happening, the database needs the latest update." }
    }

    private func totals(_ t: Trends) -> some View {
        HStack(spacing: 10) {
            tile("\(t.posts)", "posts")
            tile("\(t.bills)", "bills")
            tile("\(t.votes)", "votes")
            tile("\(t.newThisWeek)", "this week")
        }
    }

    private func tile(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(LokiFont.serifBold(22)).foregroundStyle(Color.lokiInk)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(LokiFont.ui(11, relativeTo: .caption2)).foregroundStyle(Color.lokiMuted)
        }
        .frame(maxWidth: .infinity, minHeight: 64)
        .lokiSurface(radius: 12)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func theodore(_ t: Trends) -> some View {
        if let summary {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label("Theodore's read", systemImage: "sparkles").font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiBrass)
                    Spacer()
                    Badge(label: "AI-written", symbol: "✦", tint: .lokiBrass)
                }
                Text(summary).font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
                    .fixedSize(horizontal: false, vertical: true)
                Text("From the totals on this page only. May be wrong; you decide.")
                    .font(LokiFont.ui(11, relativeTo: .caption2)).foregroundStyle(Color.lokiMuted)
            }
            .padding(14)
            .lokiSurface()
        } else if Theodore.isReady {
            Button {
                reading = true
                Task {
                    do { summary = try await Theodore.readTrends(t) } catch { self.error = Theodore.friendly(error) }
                    reading = false
                }
            } label: {
                HStack(spacing: 8) {
                    if reading { ProgressView().tint(Color.lokiBrass) }
                    Label("Where do people overlap? Ask Theodore", systemImage: "sparkles").font(LokiFont.uiBold(14))
                }
                .frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.glass)
            .disabled(reading)
        }
    }

    @ViewBuilder private func list(_ title: String, _ note: String, _ items: [Trends.PostStat], tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: title)
            Text(note).font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
            if items.isEmpty {
                Text("Not enough votes yet.").font(LokiFont.serif(15)).foregroundStyle(Color.lokiMuted)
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

    private func topics(_ t: Trends) -> some View {
        let groups = t.groups
        let most = max(groups.first?.posts ?? 1, 1)
        return VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "Topics")
            Text("Posts in each topic group. The number on the right is the share of votes that said sound.")
                .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(groups, id: \.name) { g in
                let votes = g.sound + g.unsound
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(g.name).font(LokiFont.ui(14)).foregroundStyle(Color.lokiInk)
                        Spacer()
                        Text(votes == 0 ? "no votes" : "\(Int((Double(g.sound) / Double(votes) * 100).rounded()))% sound")
                            .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                    }
                    GeometryReader { geo in
                        Capsule().fill(Color.lokiAccent.opacity(0.75))
                            .frame(width: max(6, geo.size.width * CGFloat(g.posts) / CGFloat(most)), height: 6)
                    }
                    .frame(height: 6)
                    Text("\(g.posts) \(g.posts == 1 ? "post" : "posts")")
                        .font(LokiFont.ui(11, relativeTo: .caption2)).foregroundStyle(Color.lokiMuted)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(14)
        .lokiSurface()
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

/// The export, as a file other apps can open.
struct CSVFile: Transferable {
    let text: String
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { file in
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("LOKI Trends.csv")
            try Data(file.text.utf8).write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}
