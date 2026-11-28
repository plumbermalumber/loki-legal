import SwiftUI
import Supabase

/// One shared connection to the backend. Only created once the app is configured.
let supabase = SupabaseClient(supabaseURL: Config.supabaseURL, supabaseKey: Config.supabasePublishableKey)

@main
struct LOKIApp: App {
    @State private var model = AppModel()

    init() {
        LokiFont.registerAll()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .task { await model.start() }
                .onOpenURL { url in Task { await model.handleOpenURL(url) } }
        }
    }
}
