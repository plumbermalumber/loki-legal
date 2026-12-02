import SwiftUI

/// Edit profile, AI screening switch, sign out, and leaving LOKI.
struct ProfileView: View {
    @Environment(AppModel.self) private var model
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss

    @State private var draft: Profile?
    @State private var saving = false
    @State private var saved = false
    @State private var error: String?
    @State private var confirmDeleteNow = false
    @State private var confirmSchedule = false
    @State private var leaving = false
    @State private var leaveError: String?

    enum Page: String, Hashable, CaseIterable {
        case edit = "Edit profile"
        case notifications = "Notifications"
        case accessibility = "Accessibility"
        case privacy = "Privacy and safety"
        case connectors = "Connect an AI app"
        case account = "Account"

        var symbol: String {
            switch self {
            case .edit: "person.text.rectangle"
            case .notifications: "bell"
            case .accessibility: "accessibility"
            case .privacy: "lock.shield"
            case .connectors: "sparkles"
            case .account: "person.crop.circle"
            }
        }

        var detail: String {
            switch self {
            case .edit: "Name, role, bio and interests"
            case .notifications: "What you hear about, and when"
            case .accessibility: "Text size, readable font, contrast, motion"
            case .privacy: "AI check, Private mode, blocked people"
            case .connectors: "Claude, ChatGPT and Gemini"
            case .account: "Email, sign out, delete"
            }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    identity
                    GlassEffectContainer(spacing: 0) {
                        VStack(spacing: 0) {
                            ForEach(Page.allCases, id: \.self) { page in
                                NavigationLink(value: page) {
                                    HStack(spacing: 14) {
                                        Image(systemName: page.symbol)
                                            .font(.body.weight(.medium))
                                            .foregroundStyle(Color.lokiAccent)
                                            .frame(width: 26)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(page.rawValue).font(LokiFont.uiBold(16, relativeTo: .body)).foregroundStyle(Color.lokiInk)
                                            Text(page.detail).font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color.lokiMuted)
                                    }
                                    .padding(.horizontal, 16)
                                    .frame(minHeight: 58)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                if page != Page.allCases.last { Divider().overlay(Color.lokiLine).padding(.leading, 56) }
                            }
                        }
                        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    PersuasionNote()
                }
                .padding(20)
            }
            .background(Color.lokiBackground.ignoresSafeArea())
            .navigationDestination(for: Page.self) { page in
                ScrollView {
                    VStack(spacing: 18) {
                        switch page {
                        case .edit: EditProfilePage()
                        case .notifications: notificationsCard
                        case .accessibility: AccessibilitySettings()
                        case .privacy:
                            screeningCard
                            PrivateModeCard()
                            blockedCard
                        case .connectors: ConnectorsCard()
                        case .account:
                            accountCard
                            leavingCard
                        }
                        AIFootnote().padding(.top, 4)
                    }
                    .padding(20)
                }
                .scrollDismissesKeyboard(.interactively)
                .backToTop()
                .background(Color.lokiBackground.ignoresSafeArea())
                .keyboardDoneButton()
                .navigationTitle(page.rawValue)
                .navigationBarTitleDisplayMode(.inline)
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .onAppear { if draft == nil { draft = model.profile } }
        .tint(Color.lokiAccent)
    }

    // MARK: Sections

    private var identity: some View {
        VStack(spacing: 8) {
            Seal(initial: model.profile?.initial ?? "?", size: 72, seed: model.userID?.uuidString)
            Text(model.profile?.penName ?? "")
                .font(LokiFont.serifBold(22, relativeTo: .title2))
                .foregroundStyle(Color.lokiInk)
            Text(model.profile?.role ?? "")
                .font(LokiFont.ui(14))
                .foregroundStyle(Color.lokiMuted)
            if let bio = model.profile?.bio, !bio.isEmpty {
                Text(bio)
                    .font(LokiFont.serif(15))
                    .foregroundStyle(Color.lokiInk)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var profileCard: some View {
        if let binding = Binding($draft) {
            Card {
                ProfileEditor(draft: binding)
                ErrorLine(text: error)
                PrimaryButton(title: saved ? "Saved" : "Save changes", busy: saving, action: save)
                    .disabled(draft == model.profile)
            }
        }
    }

    private var notificationsCard: some View {
        Card {
            SectionLabel(text: "Notifications")
            notifyToggle("Proposed edits", "When someone proposes an edit, or yours is accepted or declined", .edits, model.settings.notifyEdits)
            notifyToggle("Comments", "Comments, counterarguments, \"seen by the author\", and court reports on your posts", .comments, model.settings.notifyComments)
            notifyToggle("Messages", "Chat requests and new messages (the message itself never shows on your lock screen)", .messages, model.settings.notifyMessages)
            notifyToggle("Argument of the day", "A reminder each morning at 9", .daily, model.settings.notifyDaily)
            Text("Notifications also appear in your Inbox (the bell). You can turn them all off in iPhone Settings, Notifications, LOKI.")
                .font(LokiFont.ui(12, relativeTo: .caption))
                .foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func notifyToggle(_ title: String, _ detail: String, _ kind: AppModel.NotifyKind, _ value: Bool) -> some View {
        Toggle(isOn: Binding(get: { value }, set: { on in Task { await model.setNotify(kind, on) } })) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(LokiFont.ui(15)).foregroundStyle(Color.lokiInk)
                Text(detail).font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var screeningCard: some View {
        Card {
            SectionLabel(text: "AI screening")
            Toggle(isOn: Binding(
                get: { model.settings.aiScreening },
                set: { on in Task { try? await model.setAIScreening(on) } }
            )) {
                Text("Check my posts before they go up")
                    .font(LokiFont.serif(17))
                    .foregroundStyle(Color.lokiInk)
            }
            Text(Theodore.isReady
                 ? "Runs on your iPhone before you post. It looks only for conduct the guidelines don't allow, never for opinions, and nothing is kept. If it spots something, you decide. Turn it off and the community's flags do the job instead."
                 : "Needs Apple Intelligence on this iPhone. Until it's available, the community's flags do the job. \(Theodore.availability.message)")
                .font(LokiFont.ui(13, relativeTo: .footnote))
                .foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var blockedCard: some View {
        Card {
            SectionLabel(text: "Blocked")
            if library.blocks.isEmpty {
                Text("You haven't blocked anyone. Blocking hides someone's posts, comments and edits from you, and they aren't told.")
                    .font(LokiFont.ui(14))
                    .foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(library.blocks) { b in
                    HStack {
                        Text(b.label)
                            .font(LokiFont.serif(16))
                            .foregroundStyle(Color.lokiInk)
                            .lineLimit(2)
                        Spacer()
                        Button("Unblock") { Task { try? await library.unblock(b.id) } }
                            .font(LokiFont.uiBold(14))
                    }
                }
            }
        }
        .task { await library.loadBlocks() }
    }

    private var accountCard: some View {
        Card {
            SectionLabel(text: "Account")
            LabeledContent {
                Text(model.email ?? "")
                    .font(LokiFont.serif(16))
                    .foregroundStyle(Color.lokiInk)
                    .textSelection(.enabled)
            } label: {
                Text("Email").font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiInk)
            }
            Text("Used only to sign you in. Never shown to anyone, never sold.")
                .font(LokiFont.ui(13, relativeTo: .footnote))
                .foregroundStyle(Color.lokiMuted)
            Button {
                Task { await model.signOut() }
            } label: {
                Text("Sign out").font(LokiFont.uiBold(16)).frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.glass)
        }
    }

    private var leavingCard: some View {
        Card {
            SectionLabel(text: "Leaving LOKI")
            if let when = model.settings.deleteAt {
                Text("Your account will be deleted on \(when.formatted(date: .long, time: .omitted)). Change your mind any time before then.")
                    .font(LokiFont.serif(16))
                    .foregroundStyle(Color.lokiInk)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    run { try await model.cancelDeletion() }
                } label: {
                    Text("Keep my account").font(LokiFont.uiBold(16)).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glassProminent)
                .tint(Color.lokiAccent)
                .disabled(leaving)
            } else {
                Text("Deleting removes your profile, posts, votes and comments. It can't be undone.")
                    .font(LokiFont.serif(16))
                    .foregroundStyle(Color.lokiInk)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Export your work arrives with posts in a later milestone.")
                    .font(LokiFont.ui(13, relativeTo: .footnote))
                    .foregroundStyle(Color.lokiMuted)
                HStack(spacing: 10) {
                    Button { confirmSchedule = true } label: {
                        Text("Delete in 30 days").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.glass)
                    Button(role: .destructive) { confirmDeleteNow = true } label: {
                        Text("Delete now").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.glass)
                }
                .disabled(leaving)
            }
            ErrorLine(text: leaveError)
        }
        .confirmationDialog("Delete your account now?", isPresented: $confirmDeleteNow, titleVisibility: .visible) {
            Button("Delete everything now", role: .destructive) { run { try await model.deleteNow() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your profile and everything you've posted are removed right away. This can't be undone.")
        }
        .confirmationDialog("Delete your account in 30 days?", isPresented: $confirmSchedule, titleVisibility: .visible) {
            Button("Schedule deletion", role: .destructive) { run { try await model.scheduleDeletion() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You can keep using LOKI and cancel any time before the date.")
        }
    }

    // MARK: Actions

    private func save() {
        guard let d = draft else { return }
        if let problem = ProfileEditor.problem(with: d) { error = problem; return }
        saving = true; error = nil
        Task {
            defer { saving = false }
            do {
                try await model.save(d)
                draft = model.profile
                saved = true
                try? await Task.sleep(for: .seconds(1.5))
                saved = false
            } catch {
                self.error = Friendly.message(error)
            }
        }
    }

    private func run(_ work: @escaping () async throws -> Void) {
        leaving = true; leaveError = nil
        Task {
            defer { leaving = false }
            do { try await work() } catch { leaveError = Friendly.message(error) }
        }
    }
}

/// Edit profile, as its own page so it always loads your current details.
struct EditProfilePage: View {
    @Environment(AppModel.self) private var model
    @State private var draft: Profile?
    @State private var saving = false
    @State private var saved = false
    @State private var error: String?

    var body: some View {
        Group {
            if let binding = Binding($draft) {
                Card {
                    ProfileEditor(draft: binding)
                    ErrorLine(text: error)
                    PrimaryButton(title: saved ? "Saved" : "Save changes", busy: saving, action: save)
                        .disabled(draft == model.profile)
                }
            } else {
                ProgressView().frame(maxWidth: .infinity).padding(.vertical, 40)
            }
        }
        .onAppear { if draft == nil { draft = model.profile } }
        .onChange(of: model.profile) { _, fresh in if draft == nil { draft = fresh } }
    }

    private func save() {
        guard let d = draft else { return }
        if let problem = ProfileEditor.problem(with: d) { error = problem; return }
        saving = true
        error = nil
        Task {
            defer { saving = false }
            do {
                try await model.save(d)
                draft = model.profile
                saved = true
                try? await Task.sleep(for: .seconds(1.5))
                saved = false
            } catch {
                self.error = Friendly.message(error)
            }
        }
    }
}
