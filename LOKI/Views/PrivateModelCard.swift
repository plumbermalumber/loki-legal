import SwiftUI

/// Settings: choose which model Theodore thinks with. Apple's built-in model is the default;
/// LOKI's private model is larger, downloads once, and also runs only on this iPhone.
struct PrivateModelCard: View {
    @State private var brain = PrivateBrain.shared
    @State private var confirmRemove = false

    var body: some View {
        VStack(spacing: 18) {
            if brain.recovered {
                Card {
                    SectionLabel(text: "Switched back to Apple's model")
                    Text("LOKI closed unexpectedly the last time it ran, so Theodore went back to Apple's model to keep things working. You can switch the private model on again below. If it keeps happening, tell us through Contact.")
                        .font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Card {
                SectionLabel(text: "Which model Theodore uses")
                choice(title: "Apple's built-in model",
                       detail: "Comes with Apple Intelligence. Small and fast. Nothing to download.",
                       selected: !brain.useIt || brain.state != .ready,
                       enabled: true) { brain.useIt = false }
                Divider().overlay(Color.lokiLine)
                choice(title: "LOKI's private model" + (PrivateBrain.option.map { " (\($0.name))" } ?? ""),
                       detail: privateDetail,
                       selected: brain.useIt && brain.state == .ready,
                       enabled: brain.state == .ready) { brain.useIt = true }
                stateArea
            }

            Card {
                SectionLabel(text: "How it stays private")
                bullet("Both models run only on this iPhone. Your drafts, chats and checks with Theodore never leave it, and the models don't keep anything.")
                bullet("Downloading is the only time LOKI goes online for this: it fetches the model's files from Hugging Face, a public library of open models. Nothing about your writing is sent. Like any website, Hugging Face can see your internet address during the download.")
                bullet("LOKI downloads one exact, fixed version of the model and checks every file against fingerprints (SHA-256 checksums) built into the app. If anything doesn't match, LOKI deletes it and never uses it.")
                bullet("The private model is Qwen3, an open-source model from Alibaba's Qwen team in China, under the Apache 2.0 license. Anyone can inspect it. If your firm or clients don't allow models from China, keep Apple's model.")
                bullet("Bigger means better reasoning, not perfect. Theodore can still be wrong; you decide.")
                bullet("If this iPhone is short on free memory at the moment, Theodore quietly uses Apple's model for that request instead, also on this iPhone. LOKI never sends Theodore's work to Apple's servers (Private Cloud Compute).")
                bullet("This page covers Theodore only. If you connect Claude, ChatGPT or Gemini (Settings, Connect an AI app), what they read goes to that company.")
            }
        }
        .confirmationDialog("Remove the private model?", isPresented: $confirmRemove, titleVisibility: .visible) {
            Button("Remove and free up space", role: .destructive) { brain.remove() }
        } message: {
            Text("Theodore goes back to Apple's built-in model. You can download it again anytime.")
        }
    }

    private var privateDetail: String {
        guard let o = PrivateBrain.option else {
            return "Needs an iPhone with at least 8 GB of memory, such as iPhone 15 Pro or newer."
        }
        return "Larger and more thorough: \(o.comparison). A one-time download of about \(String(format: "%.1f", o.gigabytes)) GB."
    }

    @ViewBuilder private var stateArea: some View {
        switch brain.state {
        case .needsNewerSoftware:
            note("Needs iOS 27 or later. Update this iPhone in Settings, General, Software Update.")
        case .tooLittleMemory:
            note("This iPhone doesn't have enough memory to run it. Apple's built-in model keeps working.")
        case .notDownloaded:
            Button {
                brain.download()
            } label: {
                Label("Download (\(String(format: "%.1f", PrivateBrain.option?.gigabytes ?? 0)) GB)", systemImage: "arrow.down.circle")
                    .font(LokiFont.uiBold(15))
                    .frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.glassProminent)
            note("Use Wi-Fi and keep LOKI open until it finishes. It can take several minutes. If you downloaded it before, LOKI only needs to check the files.")
        case .downloading(let fraction):
            VStack(alignment: .leading, spacing: 8) {
                ProgressView(value: fraction).tint(Color.lokiAccent)
                Text(fraction > 0 ? "Downloading… \(Int(fraction * 100))%" : "Starting the download…")
                    .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                Button("Cancel", role: .cancel) { brain.cancelDownload() }
                    .font(LokiFont.uiBold(14))
            }
        case .loading:
            HStack(spacing: 8) {
                ProgressView()
                Text("Getting it ready…").font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
            }
        case .checking:
            HStack(spacing: 8) {
                ProgressView()
                Text("Checking the files are genuine…").font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
            }
        case .tampered:
            note("The downloaded files didn't match the version LOKI expects, so LOKI deleted them and didn't use them. Try again on a trusted Wi-Fi network.")
            Button("Try again") { brain.download() }
                .font(LokiFont.uiBold(15))
                .buttonStyle(.glass)
        case .ready:
            Button(role: .destructive) { confirmRemove = true } label: {
                Text("Remove the private model").font(LokiFont.uiBold(14))
            }
            .padding(.top, 2)
        case .failed:
            note("The download didn't finish. Check your connection and free space, then try again.")
            Button("Try again") { brain.download() }
                .font(LokiFont.uiBold(15))
                .buttonStyle(.glass)
        }
    }

    private func choice(title: String, detail: String, selected: Bool, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(selected ? Color.lokiAccent : Color.lokiLine)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(LokiFont.uiBold(16, relativeTo: .headline)).foregroundStyle(Color.lokiInk)
                    Text(detail).font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled || selected ? 1 : 0.85)
        .accessibilityAddTraits(selected ? .isSelected : [])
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
