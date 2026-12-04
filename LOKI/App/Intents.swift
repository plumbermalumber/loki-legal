import AppIntents

/// "Hey Siri, new idea in LOKI": saves a private idea, ready in My work.
struct NewIdeaIntent: AppIntent {
    static let title: LocalizedStringResource = "New idea"
    static let description = IntentDescription("Save an idea for an argument or bill to your private LOKI ideas.")

    @Parameter(title: "Idea", requestValueDialog: "What's your idea?")
    var text: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        await IdeaStore.shared.add(text, source: "phone")
        return .result(dialog: "Saved to your LOKI ideas.")
    }
}

/// "Hey Siri, ask Theodore in LOKI": a short answer from Theodore, on the brain the member chose.
struct AskTheodoreIntent: AppIntent {
    static let title: LocalizedStringResource = "Ask Theodore"
    static let description = IntentDescription("Ask Theodore, LOKI's writing helper. He uses the brain you chose in LOKI (Settings, Theodore's brain).")

    @Parameter(title: "Question", requestValueDialog: "What would you like to ask Theodore?")
    var question: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard Theodore.isReady else {
            return .result(dialog: "\(Theodore.availability.message)")
        }
        do {
            let answer = try await Theodore.watchAnswer(question, history: "")
            return .result(dialog: "\(answer)")
        } catch {
            return .result(dialog: "\(Theodore.friendly(error))")
        }
    }
}

struct LokiShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: NewIdeaIntent(),
                    phrases: ["New idea in \(.applicationName)",
                              "Save an idea in \(.applicationName)",
                              "Add an idea to \(.applicationName)"],
                    shortTitle: "New idea",
                    systemImageName: "lightbulb")
        AppShortcut(intent: AskTheodoreIntent(),
                    phrases: ["Ask Theodore in \(.applicationName)",
                              "Ask \(.applicationName) Theodore"],
                    shortTitle: "Ask Theodore",
                    systemImageName: "sparkles")
    }
}
