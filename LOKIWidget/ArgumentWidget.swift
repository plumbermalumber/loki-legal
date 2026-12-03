import WidgetKit
import UIKit
import SwiftUI

/// The Argument of the day on the Home Screen and Lock Screen. It reads only the public
/// argument of the day (no account, nothing about you), and tapping it opens the post in LOKI.
@main
struct LOKIWidgets: WidgetBundle {
    var body: some Widget {
        ArgumentOfTheDayWidget()
    }
}

struct ArgumentOfTheDayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ArgumentOfTheDay", provider: ArgumentProvider()) { entry in
            ArgumentWidgetView(entry: entry)
        }
        .configurationDisplayName("Argument of the day")
        .description("Today's argument from the LOKI community. Tap to read it and vote.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline])
    }
}

// MARK: Data

struct DailyArgument: Decodable {
    let id: UUID
    let kind: String
    let title: String
    let thesis: String
    let category: String
    let author: String?
    let sound: Int
    let total: Int

    var isBill: Bool { kind == "bill" }
    var soundShare: Double? { total > 0 ? Double(sound) / Double(total) : nil }

    static let sample = DailyArgument(
        id: UUID(), kind: "argument", title: "Cash bail should not decide who waits in jail",
        thesis: "Detention before trial should turn on risk, not on whether someone can pay.",
        category: "Criminal law", author: nil, sound: 18, total: 23)
}

struct ArgumentEntry: TimelineEntry {
    let date: Date
    let argument: DailyArgument?
}

enum WidgetConfig {
    // The same public project address and publishable key the app uses.
    static let url = URL(string: "https://rcjcasnlvjqqecdkbdtg.supabase.co/rest/v1/rpc/argument_of_the_day_card")!
    static let key = "sb_publishable_1Cb7PqzaBhxsBH5itrTEVw_5UJ_1On6"
}

struct ArgumentProvider: TimelineProvider {
    func placeholder(in context: Context) -> ArgumentEntry {
        ArgumentEntry(date: .now, argument: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (ArgumentEntry) -> Void) {
        if context.isPreview { completion(ArgumentEntry(date: .now, argument: .sample)); return }
        Task { completion(ArgumentEntry(date: .now, argument: await Self.fetch())) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ArgumentEntry>) -> Void) {
        Task {
            let argument = await Self.fetch()
            completion(Timeline(entries: [ArgumentEntry(date: .now, argument: argument)], policy: .after(Self.nextRefresh())))
        }
    }

    /// A little after 9 am Eastern, when a new argument is chosen, or in 3 hours for fresh vote counts.
    static func nextRefresh(from now: Date = .now) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/New_York") ?? .current
        let threeHours = now.addingTimeInterval(3 * 3600)
        guard let next = cal.nextDate(after: now, matching: DateComponents(hour: 9, minute: 5), matchingPolicy: .nextTime) else { return threeHours }
        return min(next, threeHours)
    }

    static func fetch() async -> DailyArgument? {
        var request = URLRequest(url: WidgetConfig.url)
        request.httpMethod = "POST"
        request.setValue(WidgetConfig.key, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data("{}".utf8)
        request.timeoutInterval = 15
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try? JSONDecoder().decode(DailyArgument.self, from: data)
    }
}

// MARK: Look

private extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
    static func adaptive(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(Color(hex: dark)) : UIColor(Color(hex: light)) })
    }
    static let paper = adaptive(0xF2EBDC, 0x1B1915)
    static let ink = adaptive(0x1F1B16, 0xEDE6D6)
    static let muted = adaptive(0x6B6255, 0xA69C8B)
    static let brass = adaptive(0x9A7A34, 0xCDAD63)
    static let federal = adaptive(0x2B4C7E, 0x8FB0E0)
    static let okGreen = adaptive(0x4B6A3A, 0x9DBD86)
}

struct ArgumentWidgetView: View {
    let entry: ArgumentEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        content
            .widgetURL(entry.argument.map { URL(string: "loki-legal://post/\($0.id.uuidString)")! })
            .containerBackground(for: .widget) {
                // Full color: LOKI's paper. Tinted or clear Home Screens: the system's Liquid Glass.
                if renderingMode == .fullColor {
                    LinearGradient(colors: [Color.paper, Color.paper.opacity(0.92)], startPoint: .top, endPoint: .bottom)
                } else {
                    Color.clear
                }
            }
    }

    @ViewBuilder private var content: some View {
        switch family {
        case .accessoryInline:
            Text(entry.argument.map { "⚖ \($0.title)" } ?? "⚖ LOKI")
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text("ARGUMENT OF THE DAY").font(.system(size: 10, weight: .bold)).widgetAccentable()
                Text(entry.argument?.title ?? "Opens once there are 5 posts")
                    .font(.system(.headline, design: .serif)).lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            if let a = entry.argument { card(a) } else { empty }
        }
    }

    private var header: some View {
        HStack(spacing: 5) {
            Text("LOKI").font(.system(size: 11, weight: .heavy, design: .serif)).tracking(2.5)
            Text("·").foregroundStyle(Color.muted)
            Text("ARGUMENT OF THE DAY").font(.system(size: 9.5, weight: .bold)).tracking(1.1)
                .foregroundStyle(Color.brass).lineLimit(1).minimumScaleFactor(0.8)
        }
        .foregroundStyle(Color.ink)
        .widgetAccentable()
    }

    private func card(_ a: DailyArgument) -> some View {
        VStack(alignment: .leading, spacing: family == .systemSmall ? 6 : 8) {
            header
            if family != .systemSmall {
                Text((a.isBill ? "§ Proposed bill · " : "") + a.category.uppercased())
                    .font(.system(size: 10, weight: .semibold)).tracking(0.8).foregroundStyle(Color.muted).lineLimit(1)
            }
            Text(a.title)
                .font(.system(family == .systemLarge ? .title2 : (family == .systemSmall ? .subheadline : .headline), design: .serif).weight(.bold))
                .foregroundStyle(Color.ink)
                .lineLimit(family == .systemSmall ? 4 : 3)
                .minimumScaleFactor(0.85)
            if family != .systemSmall {
                Text(a.thesis)
                    .font(.system(family == .systemLarge ? .body : .footnote, design: .serif))
                    .foregroundStyle(Color.ink.opacity(0.82))
                    .lineLimit(family == .systemLarge ? 7 : 2)
            }
            Spacer(minLength: 0)
            footer(a)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder private func footer(_ a: DailyArgument) -> some View {
        if let share = a.soundShare, family != .systemSmall {
            VStack(alignment: .leading, spacing: 4) {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.muted.opacity(0.2))
                        Capsule().fill(Color.okGreen).frame(width: max(6, g.size.width * share)).widgetAccentable()
                    }
                }
                .frame(height: 5)
                Text("\(Int((share * 100).rounded()))% sound · \(a.total) vote\(a.total == 1 ? "" : "s") · Tap to vote")
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(Color.muted)
            }
        } else {
            Text(family == .systemSmall ? "Tap to read" : "No votes yet · Tap to read and vote")
                .font(.system(size: 11, weight: .medium)).foregroundStyle(Color.federal)
        }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            Spacer(minLength: 0)
            Text("Starts once the community has 5 posts.")
                .font(.system(.subheadline, design: .serif)).foregroundStyle(Color.ink)
            Text("Open LOKI to write one.").font(.system(size: 11)).foregroundStyle(Color.muted)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
