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
    @Environment(\.scenePhase) private var scenePhase

    init() {
        LokiFont.registerAll()
        PrivateModelFiles.configure()
        PrivateBrain.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .modifier(AccessibilityRoot())
                // The app switcher shows a snapshot of the last screen. Cover it, so drafts and
                // chats aren't visible over someone's shoulder.
                .overlay { if scenePhase != .active && !AppLock.shared.checking { PrivacyCover() } }
                .environment(model)
                .task { await model.start() }
                .onChange(of: scenePhase) { _, phase in
                    if phase != .active { Vault.flush() }
                    if phase == .background { AppLock.shared.lockIfEnabled() }
                    if phase == .active { Task { await AppLock.shared.autoUnlock() } }
                }
                .onOpenURL { url in
                    // Shared post links open the post; anything else is a sign-in link.
                    if !Router.shared.handle(url) {
                        Task { await model.handleOpenURL(url) }
                    }
                }
        }
    }
}

/// Shown in the app switcher instead of whatever was on screen.
struct PrivacyCover: View {
    var body: some View {
        ZStack {
            // Plain on purpose: a logo here flashed between sizes when LOKI opened.
            Color.lokiBackground.ignoresSafeArea()
        }
        .accessibilityHidden(true)
    }
}
