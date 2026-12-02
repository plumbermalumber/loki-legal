import SwiftUI
import Supabase

/// One shared connection to the backend. Only created once the app is configured.
let supabase = SupabaseClient(
    supabaseURL: Config.supabaseURL,
    supabaseKey: Config.supabasePublishableKey,
    // Opt in to the package's newer behavior: the saved sign-in is always reported at launch,
    // and AppModel checks whether it has expired.
    options: SupabaseClientOptions(auth: .init(emitLocalSessionAsInitialSession: true))
)

@main
struct LOKIApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel()

    init() {
        LokiFont.registerAll()
        PrivateModelFiles.configure()
        PrivateBrain.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .modifier(AccessibilityRoot())
                .environment(model)
                .task { await model.start() }
                .onOpenURL { url in
                    // Shared post links open the post; anything else is a sign-in link.
                    if !Router.shared.handle(url) {
                        Task { await model.handleOpenURL(url) }
                    }
                }
        }
    }
}
