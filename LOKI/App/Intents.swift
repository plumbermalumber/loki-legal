import AppIntents
import Foundation

/// Siri and Shortcuts for LOKI. Off until the member turns it on (Settings, Connect an AI app).
///
/// Every action is content-free: Siri only opens a place in LOKI. Nothing you write, and nothing
/// you say to Siri, is passed into LOKI or back out, and LOKI never adds posts, drafts, ideas or
/// case details to Spotlight or Siri.
enum SiriAccess {
    static let key = "loki.siri"
    static var isOn: Bool { UserDefaults.standard.bool(forKey: key) }

    struct TurnedOff: Error, CustomLocalizedStringResourceConvertible {
        var localizedStringResource: LocalizedStringResource {
            "Siri is turned off for LOKI. To use it, open LOKI, then Settings, Connect an AI app, and turn on Siri."
        }
    }

    /// Opens LOKI at a place, if Siri is allowed.
    static func open(_ path: String) throws -> OpenURLIntent {
        guard isOn else { throw TurnedOff() }
        return OpenURLIntent(URL(string: "loki-legal://\(path)")!)
    }
}

struct OpenArgumentOfTheDayIntent: AppIntent {
    static let title: LocalizedStringResource = "Argument of the day"
    static let description = IntentDescription("Opens today's Argument of the day in LOKI.")

    func perform() async throws -> some IntentResult & OpensIntent {
        .result(opensIntent: try SiriAccess.open("today"))
    }
}

struct StartWritingIntent: AppIntent {
    static let title: LocalizedStringResource = "Start writing"
    static let description = IntentDescription("Opens Write in LOKI, where Theodore can help.")

    func perform() async throws -> some IntentResult & OpensIntent {
        .result(opensIntent: try SiriAccess.open("write"))
    }
}

struct OpenIdeasIntent: AppIntent {
    static let title: LocalizedStringResource = "My ideas"
    static let description = IntentDescription("Opens your private ideas in LOKI.")

    func perform() async throws -> some IntentResult & OpensIntent {
        .result(opensIntent: try SiriAccess.open("ideas"))
    }
}

struct OpenNotificationsIntent: AppIntent {
    static let title: LocalizedStringResource = "LOKI notifications"
    static let description = IntentDescription("Opens your notifications in LOKI.")

    func perform() async throws -> some IntentResult & OpensIntent {
        .result(opensIntent: try SiriAccess.open("inbox"))
    }
}

struct LokiShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: OpenArgumentOfTheDayIntent(),
                    phrases: ["Argument of the day in \(.applicationName)",
                              "Open \(.applicationName) Argument of the day"],
                    shortTitle: "Argument of the day",
                    systemImageName: "star")
        AppShortcut(intent: StartWritingIntent(),
                    phrases: ["Start writing in \(.applicationName)",
                              "Write in \(.applicationName)"],
                    shortTitle: "Start writing",
                    systemImageName: "square.and.pencil")
        AppShortcut(intent: OpenIdeasIntent(),
                    phrases: ["Open my ideas in \(.applicationName)",
                              "Show my \(.applicationName) ideas"],
                    shortTitle: "My ideas",
                    systemImageName: "lightbulb")
        AppShortcut(intent: OpenNotificationsIntent(),
                    phrases: ["Open \(.applicationName) notifications",
                              "Show my \(.applicationName) notifications"],
                    shortTitle: "Notifications",
                    systemImageName: "bell")
    }
}
