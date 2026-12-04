import SwiftUI
import UIKit
import Supabase

/// Private mode: keep everything on this iPhone while writing.
enum PrivateMode {
    static let key = "loki.privateMode"
    static var isOn: Bool { UserDefaults.standard.bool(forKey: key) }
}

/// Profile card: connector links for Claude, ChatGPT and Gemini.
struct ConnectorsCard: View {
    @State private var keys: [ConnectorKey] = []
    @State private var creating = false
    @State private var error: String?

    private var active: [ConnectorKey] { keys.filter { $0.revokedAt == nil } }

    var body: some View {
        Card {
            SectionLabel(text: "Connect an AI app")
            Text("Use LOKI inside Claude, ChatGPT or Gemini, on your own plan. The AI can search the library, read your posts and ideas, and save ideas and drafts back to you. It can never post, vote, comment or message for you. Unlike Theodore, these run on that company's servers: what they read leaves this iPhone.")
                .font(LokiFont.ui(13, relativeTo: .footnote))
                .foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(active) { key in
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(key.label).font(LokiFont.uiBold(15)).foregroundStyle(Color.lokiInk)
                        Text(key.lastUsedAt.map { "Last used \($0.formatted(.relative(presentation: .named)))" } ?? "Not used yet")
                            .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                    }
                    Spacer()
                    Button("Revoke", role: .destructive) { revoke(key.id) }
                        .font(LokiFont.uiBold(14))
                }
            }
            ErrorLine(text: error)
            Button { creating = true } label: {
                Label("Create a connector link", systemImage: "link.badge.plus")
                    .font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 32)
            }
            .buttonStyle(.glass)
        }
        .task { await load() }
        .sheet(isPresented: $creating, onDismiss: { Task { await load() } }) { CreateConnectorSheet() }
    }

    private func load() async {
        keys = (try? await supabase.from("connector_keys").select("id,label,created_at,last_used_at,use_count,revoked_at")
            .order("created_at", ascending: false).execute().value) ?? []
    }

    private struct RevokeParam: Encodable, Sendable { let p_id: UUID }

    private func revoke(_ id: UUID) {
        Task {
            do {
                try await supabase.rpc("revoke_connector_key", params: RevokeParam(p_id: id)).execute()
                await load()
            } catch {
                self.error = Friendly.message(error)
            }
        }
    }
}

struct CreateConnectorSheet: View {
    @Environment(\.dismiss) private var dismiss

    enum App: String, CaseIterable, Identifiable {
        case claude = "Claude", chatgpt = "ChatGPT", gemini = "Gemini", other = "Other"
        var id: String { rawValue }

        var steps: [String] {
            switch self {
            case .claude:
                return ["In Claude (claude.ai or the Claude app), open Settings, then Connectors.",
                        "Choose Add custom connector.",
                        "Name it LOKI and paste your link as the URL. Then Add.",
                        "In a chat, turn LOKI on from the tools menu and ask, for example, “Search LOKI for geofence arguments.”"]
            case .chatgpt:
                return ["In ChatGPT on the web, open Settings, then Apps & Connectors, then Advanced, and turn on Developer mode.",
                        "Back in Apps & Connectors, choose Create.",
                        "Name it LOKI, paste your link as the URL, and choose No authentication. Then Create.",
                        "Availability depends on your ChatGPT plan."]
            case .gemini:
                return ["Where your Gemini plan supports custom connectors (MCP servers), add a new one.",
                        "Name it LOKI and paste your link as the server URL, with no sign-in.",
                        "Availability varies by plan and region."]
            case .other:
                return ["Any app that supports remote MCP servers (streamable HTTP) can use this link.",
                        "Paste it as the server URL. No other sign-in is needed."]
            }
        }
    }

    @State private var app: App = .claude
    @State private var link: String?
    @State private var busy = false
    @State private var error: String?
    @State private var copied = false
    @State private var understood = false

    private struct CreateParam: Encodable, Sendable { let p_label: String }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Picker("App", selection: $app) {
                        ForEach(App.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .disabled(link != nil)

                    if let link {
                        Card {
                            SectionLabel(text: "Your private link")
                            Text(link)
                                .font(.system(.footnote, design: .monospaced))
                                .foregroundStyle(Color.lokiInk)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                            PrimaryButton(title: copied ? "Copied" : "Copy link") {
                                UIPasteboard.general.string = link
                                copied = true
                            }
                            Text("Treat it like a password: anyone with it can read your ideas and save to them. It's shown only once. If you lose it, revoke it and make a new one.")
                                .font(LokiFont.ui(12, relativeTo: .caption))
                                .foregroundStyle(Color.lokiWarn)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        VStack(alignment: .leading, spacing: 10) {
                            SectionLabel(text: "Add it to \(app.rawValue)")
                            ForEach(Array(app.steps.enumerated()), id: \.offset) { i, step in
                                HStack(alignment: .firstTextBaseline, spacing: 10) {
                                    Text("\(i + 1)").font(LokiFont.display(17)).foregroundStyle(Color.lokiBrass)
                                    Text(step).font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    } else {
                        Text("You'll get a private link to paste into \(app.rawValue). Drafts and ideas it saves show up in My work, under Ideas, labeled with where they came from.")
                            .font(LokiFont.serif(16))
                            .foregroundStyle(Color.lokiInk)
                            .fixedSize(horizontal: false, vertical: true)
                        leavesPhone
                        ErrorLine(text: error)
                        PrimaryButton(title: "Create link for \(app.rawValue)", busy: busy, action: create)
                            .disabled(!understood)
                            .opacity(understood ? 1 : 0.5)
                    }
                }
                .padding(20)
            }
            .lokiBackdrop()
            .navigationTitle("Connect an AI app")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .tint(Color.lokiAccent)
    }

    private var company: String {
        switch app {
        case .claude: "Anthropic"
        case .chatgpt: "OpenAI"
        case .gemini: "Google"
        case .other: "the company that runs it"
        }
    }

    /// One plain warning before anything is shared: this is the opposite of Theodore.
    private var leavesPhone: some View {
        Card {
            Label("This leaves your iPhone", systemImage: "icloud.and.arrow.up")
                .font(LokiFont.uiBold(17, relativeTo: .headline))
                .foregroundStyle(Color.lokiWarn)
            Text("Theodore runs only on this iPhone. \(app.rawValue) doesn't. Once you connect it, anything it reads from LOKI (library posts, your posts, your private ideas and drafts) is sent to \(company) and handled under \(company)'s own privacy and data-retention terms and your plan's settings, not LOKI's. That can include keeping it, and, depending on your plan and settings, using it to improve their models.")
                .font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
                .fixedSize(horizontal: false, vertical: true)
            Text("Lawyers: under the ABA's Formal Opinion 512 on generative AI, putting client information into an AI tool can require your client's informed consent first. Keep confidential client details out of ideas and drafts an AI app can read.")
                .font(LokiFont.ui(14)).foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
            Text("You can revoke the link anytime. That stops future access; it can't pull back what \(company) already received.")
                .font(LokiFont.ui(14)).foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
            Toggle(isOn: $understood) {
                Text("I understand my LOKI content will go to \(company)")
                    .font(LokiFont.uiBold(15)).foregroundStyle(Color.lokiInk)
            }
        }
    }

    private func create() {
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do {
                let secret: String = try await supabase.rpc("create_connector_key", params: CreateParam(p_label: app.rawValue)).execute().value
                link = Config.supabaseURL.appendingPathComponent("functions/v1/mcp").absoluteString + "?key=" + secret
            } catch {
                self.error = Friendly.message(error)
            }
        }
    }
}

/// Settings card: Siri and Shortcuts. Off until turned on, and content-free.
struct SiriCard: View {
    @AppStorage(SiriAccess.key) private var on = false

    var body: some View {
        Card {
            SectionLabel(text: "Siri and Shortcuts")
            Toggle(isOn: $on) {
                Text("Let Siri open LOKI")
                    .font(LokiFont.serif(17))
                    .foregroundStyle(Color.lokiInk)
            }
            Text("Say “Argument of the day in LOKI”, “Start writing in LOKI”, “Open my ideas in LOKI” or “Open LOKI notifications”.")
                .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
            Text("Siri only opens a place in LOKI. Nothing you write, and nothing you say to Siri, passes into LOKI or back out, and LOKI never adds your posts, drafts, ideas or case details to Spotlight or Siri. Apple handles your voice request under its own privacy terms (on this iPhone, or on its Private Cloud Compute servers, which keep nothing and can be checked by outside researchers).")
                .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Profile card: Private mode.
struct PrivateModeCard: View {
    @AppStorage(PrivateMode.key) private var on = false

    var body: some View {
        Card {
            SectionLabel(text: "Private mode")
            Toggle(isOn: $on) {
                Text("Keep everything on this iPhone while I write")
                    .font(LokiFont.serif(17))
                    .foregroundStyle(Color.lokiInk)
            }
            Text("Theodore, Explain it simply and the conduct check already run only on your iPhone. Private mode also turns off Zelda, who sends citation text to CourtListener, and shows a reminder while you write. Drafts never leave your phone until you publish.")
                .font(LokiFont.ui(13, relativeTo: .footnote))
                .foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
