import SwiftUI

/// Settings, Theodore's brain: Apple's on-device model (the default), Apple's Private Cloud
/// Compute, or an open model downloaded once that runs on this iPhone.
struct PrivateModelCard: View {
    @State private var brain = PrivateBrain.shared
    @State private var confirmRemove: PrivateBrain.Option?
    @AppStorage(PrivateMode.key) private var privateMode = false

    var body: some View {
        VStack(spacing: 18) {
            if brain.recovered {
                Card {
                    SectionLabel(text: "Switched back to Apple's model")
                    Text("LOKI closed unexpectedly the last time it ran, so Theodore went back to Apple's on-device model to keep things working. You can choose your downloaded model again below. If it keeps happening, tell us through Contact.")
                        .font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Card {
                SectionLabel(text: "Apple")
                choice(title: "Apple on-device",
                       badge: "On this iPhone",
                       detail: "Apple Intelligence's built-in model. Small and fast, works offline, no limits.",
                       selected: brain.brain == .apple) { brain.brain = .apple }
                Divider().overlay(Color.lokiLine)
                choice(title: "Apple Private Cloud Compute",
                       badge: "Apple's servers",
                       detail: "Apple's larger model, the one behind Siri and Apple Intelligence. Stronger reasoning and room for much longer drafts. Needs internet and has a daily limit (more with iCloud+). Apple says its servers keep nothing, and outside researchers can check that.",
                       selected: brain.brain == .cloud) { brain.brain = .cloud }
                if brain.brain == .cloud, let problem = PrivateBrain.cloudProblem {
                    note("\(problem) Until then, Theodore uses Apple's on-device model.")
                }
            }

            Card {
                SectionLabel(text: "Download a model to this iPhone")
                if !PrivateBrain.supportsDownloads {
                    note("Needs iOS 27 or later. Update this iPhone in Settings, General, Software Update.")
                } else if PrivateBrain.options.isEmpty {
                    note("This iPhone doesn't have enough memory to run one. Apple's models keep working.")
                } else {
                    note("Open models that run entirely on this iPhone, offline. Download once; tap one to use it.")
                    ForEach(PrivateBrain.options) { option in
                        Divider().overlay(Color.lokiLine)
                        modelRow(option)
                    }
                }
            }

            Card {
                SectionLabel(text: "How it stays private")
                bullet("Apple on-device and every downloaded model run only on this iPhone. Your drafts, chats and checks with Theodore never leave it, and the models don't keep anything.")
                bullet("Your drafts and Theodore chats are saved in files iOS encrypts with your passcode, left out of backups, and erased when you sign out.")
                bullet("Apple Private Cloud Compute sends Theodore's requests to Apple's servers. It's used only if you choose it here, never as a quiet fallback, and Private mode always keeps Theodore on this iPhone.")
                bullet("Downloading a model is the only time LOKI goes online for it: it fetches the files (in the background, so you can keep using your iPhone) from Hugging Face, a public library of open models. Nothing about your writing is sent. Like any website, Hugging Face can see your internet address during the download.")
                bullet("LOKI downloads one exact, fixed version of each model and checks every file against fingerprints (SHA-256 checksums) built into the app. If anything doesn't match, LOKI deletes it and never uses it.")
                bullet("Qwen comes from Alibaba's Qwen team in China. Gemma comes from Google in the United States. Both are open models under the Apache 2.0 license. If your firm or clients don't allow models from China, choose Gemma or Apple.")
                bullet("Bigger means better reasoning, not perfect. Theodore can still be wrong; you decide.")
                bullet("If this iPhone is short on free memory at the moment, Theodore uses Apple's on-device model for that request instead.")
                bullet("This page covers Theodore only. If you connect Claude, ChatGPT or Gemini (Settings, Connect an AI app), what they read goes to that company.")
            }
        }
        .confirmationDialog("Remove \(confirmRemove?.name ?? "this model")?",
                            isPresented: Binding(get: { confirmRemove != nil }, set: { if !$0 { confirmRemove = nil } }),
                            titleVisibility: .visible) {
            Button("Remove and free up space", role: .destructive) {
                if let o = confirmRemove { brain.remove(o) }
                confirmRemove = nil
            }
        } message: {
            Text("You can download it again anytime.")
        }
    }

    // MARK: One downloadable model

    private func modelRow(_ option: PrivateBrain.Option) -> some View {
        let state = brain.states[option.id] ?? .notDownloaded
        let selected = brain.brain == .local && brain.chosen == option.id && state == .ready
        return VStack(alignment: .leading, spacing: 8) {
            choice(title: option.name,
                   badge: String(format: "%.1f GB", option.gigabytes),
                   detail: "\(option.maker). \(option.detail)",
                   selected: selected,
                   enabled: state == .ready) {
                brain.chosen = option.id
                brain.brain = .local
            }
            stateArea(option, state)
                .padding(.leading, 32)
        }
    }

    @ViewBuilder private func stateArea(_ option: PrivateBrain.Option, _ state: PrivateBrain.State) -> some View {
        switch state {
        case .notDownloaded:
            Button {
                brain.download(option)
            } label: {
                Label(PrivateModelFiles.hasFiles(option) ? "Check and use" : "Download", systemImage: "arrow.down.circle")
                    .font(LokiFont.uiBold(14))
            }
            .buttonStyle(.glass)
            .disabled(brain.downloadingID != nil)
        case .downloading(let fraction):
            VStack(alignment: .leading, spacing: 6) {
                ProgressView(value: fraction).tint(Color.lokiAccent)
                Text(fraction > 0 ? "Downloading… \(Int(fraction * 100))%. You can leave LOKI or lock your iPhone; it keeps going. Don't swipe LOKI away in the app switcher, or it stops." : "Starting…")
                    .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                Button("Cancel", role: .cancel) { brain.cancelDownload() }
                    .font(LokiFont.uiBold(14))
            }
        case .checking:
            HStack(spacing: 8) {
                ProgressView()
                Text("Checking the files are genuine…").font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
            }
        case .ready:
            Button(role: .destructive) { confirmRemove = option } label: {
                Text("Remove").font(LokiFont.uiBold(14))
            }
        case .failed:
            note("The download didn't finish. Check your connection and free space, then try again.")
            Button("Try again") { brain.download(option) }
                .font(LokiFont.uiBold(14))
                .buttonStyle(.glass)
        case .tampered:
            note("The files didn't match the version LOKI expects, so LOKI deleted them and didn't use them. Try again on a trusted Wi-Fi network.")
            Button("Try again") { brain.download(option) }
                .font(LokiFont.uiBold(14))
                .buttonStyle(.glass)
        case .noRoom:
            note("Not enough free storage on this iPhone. Free up space in iPhone Settings, General, iPhone Storage, then try again.")
            Button("Try again") { brain.download(option) }
                .font(LokiFont.uiBold(14))
                .buttonStyle(.glass)
        }
    }

    // MARK: Pieces

    private func choice(title: String, badge: String, detail: String, selected: Bool, enabled: Bool = true,
                        action: @escaping () -> Void) -> some View {
        Button { if enabled { action() } } label: {
            HStack(alignment: .top, spacing: 12) {
                // Dashed until a model is downloaded, so it's clear it can't be picked yet.
                Image(systemName: selected ? "checkmark.circle.fill" : (enabled ? "circle" : "circle.dashed"))
                    .font(.system(size: 20))
                    .foregroundStyle(selected ? Color.lokiAccent : Color.lokiMuted)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(title).font(LokiFont.uiBold(16, relativeTo: .headline)).foregroundStyle(Color.lokiInk)
                        Text(badge).font(LokiFont.ui(11, relativeTo: .caption2)).foregroundStyle(Color.lokiBrass)
                    }
                    Text(detail).font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityHint(enabled ? "" : "Download it first")
    }

    private func note(_ text: String) -> some View {
        Text(text).font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("•").foregroundStyle(Color.lokiBrass)
            Text(text).font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
