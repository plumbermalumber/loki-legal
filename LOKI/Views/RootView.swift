import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var splash = true

    var body: some View {
        ZStack {
            Color.lokiBackground.ignoresSafeArea()
            switch model.phase {
            case .loading:
                ProgressView().tint(Color.lokiMuted)
                    .accessibilityLabel("Loading")
            case .setupNeeded:
                SetupNeededView()
            case .signedOut:
                SignInView()
            case .needsProfile:
                ProfileSetupView()
            case .ready:
                MainView()
            case .failed(let message):
                FailedView(message: message)
            }
        }
        .overlay {
            if splash {
                SplashView {
                    splash = false
                    Task {
                        try? await Task.sleep(for: .seconds(8))
                        PrivateBrain.shared.settled()
                    }
                }
            }
        }
        .animation(.smooth(duration: 0.35), value: model.phase)
        .tint(Color.lokiAccent)
    }
}

private struct SetupNeededView: View {
    var body: some View {
        VStack(spacing: 18) {
            Masthead()
            Card {
                SectionLabel(text: "One step left")
                Text("Open Config.swift in Xcode and paste your Supabase Project URL and publishable key. Then build again.")
                    .font(LokiFont.serif())
                    .foregroundStyle(Color.lokiInk)
            }
        }
        .padding(24)
    }
}

private struct FailedView: View {
    @Environment(AppModel.self) private var model
    let message: String

    var body: some View {
        VStack(spacing: 18) {
            Masthead(compact: true)
            Card {
                Text(message).font(LokiFont.serif()).foregroundStyle(Color.lokiInk)
                PrimaryButton(title: "Try again") { Task { await model.retry() } }
                Button("Sign out") { Task { await model.signOut() } }
                    .font(LokiFont.ui())
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(24)
    }
}
