import SwiftUI

/// Edit profile, AI screening switch, sign out, and leaving LOKI.
struct ProfileView: View {
    @Environment(AppModel.self) private var model
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    /// Moderators: opens a reported post in the main app.
    var onOpenPost: (UUID) -> Void = { _ in }

    @State private var draft: Profile?
    @State private var saving = false
    @State private var saved = false
    @State private var error: String?
    @State private var confirmDeleteNow = false
    @State private var confirmSchedule = false
    @State private var leaving = false
    @State private var leaveError: String?
    @State private var changingEmail = false
    @State private var newEmail = ""
    @State private var emailNote: String?
    @State private var lockOn = AppLock.shared.isEnabled

    /// Kept short enough to fit on one screen without scrolling.
    enum Page: String, Hashable, CaseIterable {
        case account = "Account"
        case edit = "Profile"
        case notifications = "Notifications"
        case ai = "Theodore and AI apps"
        case privacy = "Privacy and safety"
        case display = "Display"
        case moderator = "Moderate"
        case acknowledgments = "Acknowledgments"

        var symbol: String {
            switch self {
            case .account: "person.crop.circle"
            case .edit: "person.text.rectangle"
            case .notifications: "bell"
            case .ai: "sparkles"
            case .privacy: "lock.shield"
            case .display: "textformat.size"
            case .moderator: "shield.lefthalf.filled"
            case .acknowledgments: "heart.text.square"
            }
        }

        var detail: String {
            switch self {
            case .account: "Email, Face ID, sign out"
            case .edit: "Loki number, role, interests"
            case .notifications: "What you hear about"
            case .ai: "Theodore's brain, Claude, ChatGPT, Gemini"
            case .privacy: "AI check, Private mode, blocked"
            case .display: "Theme, text size, contrast"
            case .moderator: "Reports, messages, polls"
            case .acknowledgments: ""
            }
        }
    }

    var body: some View {
        NavigationStack {
            // One card that fits the screen without scrolling. Only with very large text
            // does it scroll, so nothing is ever cut off.
            ViewThatFits(in: .vertical) {
                menu
                ScrollView { menu }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .lokiBackdrop()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Page.self) { page in
                ScrollView {
                    VStack(spacing: 18) {
                        switch page {
                        case .account:
                            accountCard
                            leavingCard
                        case .edit: EditProfilePage()
                        case .notifications: NotificationSettings()
                        case .ai:
                            PrivateModelCard()
                            ConnectorsCard()
                        case .privacy:
                            screeningCard
                            PrivateModeCard()
                            blockedCard
                        case .display:
                            Card { ThemePicker() }
                            TabSettings()
                            AccessibilitySettings()
                            AppearanceSettings()
                        case .moderator:
                            ModeratorModeCard()
                            ReviewView(onOpenPost: onOpenPost)
                            ModeratorMessages()
                        case .acknowledgments: Acknowledgments()
                        }
                        AIFootnote().padding(.top, 4)
                    }
                    .padding(20)
                }
                .scrollDismissesKeyboard(.interactively)
                .backToTop()
                .lokiBackdrop()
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

    /// The main Settings list.
    private var menu: some View {
        VStack(spacing: 22) {
            identity
            GlassEffectContainer(spacing: 0) {
                VStack(spacing: 0) {
                    ForEach(pages, id: \.self) { page in
                        NavigationLink(value: page) {
                            HStack(spacing: 16) {
                                // The theme's own accent, on a soft disc of the same color.
                                Image(systemName: page.symbol)
                                    .font(.system(size: 19, weight: .medium))
                                    .foregroundStyle(Color.lokiAccent)
                                    .frame(width: 40, height: 40)
                                    .background(Color.lokiAccent.opacity(0.13), in: Circle())
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(page.rawValue).font(LokiFont.uiBold(18, relativeTo: .body)).foregroundStyle(Color.lokiInk)
                                    Text(page.detail).font(LokiFont.ui(14, relativeTo: .subheadline)).foregroundStyle(Color.lokiMuted)
                                        .lineLimit(2)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color.lokiMuted)
                            }
                            .padding(.horizontal, 18)
                            .padding(.vertical, 8)
                            .frame(minHeight: 64)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if page != pages.last { Divider().overlay(Color.lokiLine).padding(.leading, 74) }
                    }
                }
                .padding(.vertical, 6)
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
            NavigationLink(value: Page.acknowledgments) {
                Text("Acknowledgments and licenses").font(LokiFont.ui(13))
            }
            .foregroundStyle(Color.lokiMuted)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .padding(.bottom, 8)
    }

    // MARK: Sections

    private var pages: [Page] {
        Page.allCases.filter { $0 != .acknowledgments && ($0 != .moderator || model.isModerator) }
    }

    /// Just who's signed in. LOKI has no profile pictures or bios.
    private var identity: some View {
        VStack(spacing: 6) {
            Image(systemName: "person.crop.circle")
                .font(.system(size: 36, weight: .light))
                .foregroundStyle(Color.lokiAccent)
                .accessibilityHidden(true)
            // The same lettering as LOKI at the top of the main screen.
            Text(model.profile?.penName ?? "")
                .font(LokiFont.display(30, relativeTo: .title))
                .tracking(1.5)
                .foregroundStyle(Color.lokiInk)
            Text(model.profile?.role ?? "")
                .font(LokiFont.ui(16))
                .foregroundStyle(Color.lokiMuted)
        }
        .padding(.top, 8)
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
                 ? "Runs with Theodore's brain before you post (on your iPhone, unless you chose Apple's Private Cloud Compute). It looks only for conduct the guidelines don't allow, never for opinions, and nothing is kept. If it spots something, you decide. Turn it off and the community's flags do the job instead."
                 : "Needs Apple Intelligence, or LOKI's private model (Settings, Theodore's brain). Until then, the community's flags do the job. \(Theodore.availability.message)")
                .font(LokiFont.ui(13, relativeTo: .footnote))
                .foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var blockedCard: some View {
        Card {
            SectionLabel(text: "Blocked")
            if library.blocks.isEmpty {
                Text("You haven't blocked anyone. Blocking hides someone's posts and markups from you, and they aren't told.")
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
            Text("Used only to sign you in. Never shown to anyone, never sold. It is the only way into your account, so use one you'll keep.")
                .font(LokiFont.ui(13, relativeTo: .footnote))
                .foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
            Button("Change email") { newEmail = ""; changingEmail = true }
                .font(LokiFont.uiBold(14))
            if let emailNote {
                Text(emailNote)
                    .font(LokiFont.ui(13, relativeTo: .footnote))
                    .foregroundStyle(Color.lokiInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if AppLock.shared.isAvailable {
                Toggle(isOn: Binding(get: { lockOn }, set: { on in
                    Task { if await AppLock.shared.setEnabled(on) { lockOn = on } }
                })) {
                    Text("Lock LOKI with \(AppLock.shared.methodName)")
                        .font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiInk)
                }
                Text("Asks for \(AppLock.shared.methodName) when you open LOKI or come back to it.")
                    .font(LokiFont.ui(13, relativeTo: .footnote))
                    .foregroundStyle(Color.lokiMuted)
            }
            Text("Signing out erases your unpublished draft, revisions and Theodore chats from this iPhone. Your posts and ideas stay in your account.")
                .font(LokiFont.ui(13, relativeTo: .footnote))
                .foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                Task { await model.signOut() }
            } label: {
                Text("Sign out").font(LokiFont.uiBold(16)).frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.glass)
        }
        .alert("Change email", isPresented: $changingEmail) {
            TextField("New email", text: $newEmail)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Send links") { sendEmailChange() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("We'll email a link to your current address and one to the new address. Open both on this iPhone to finish. Pick an email you'll keep.")
        }
    }

    private func sendEmailChange() {
        let e = newEmail.trimmingCharacters(in: .whitespacesAndNewlines)
        guard e.contains("@"), e.contains(".") else { emailNote = "That doesn't look like an email address."; return }
        Task {
            do {
                try await model.changeEmail(to: e)
                emailNote = "Check both inboxes, \(model.email ?? "your current email") and \(e), and open each link on this iPhone. Your email changes once both are opened."
            } catch {
                emailNote = Friendly.message(error)
            }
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
                .lokiAction()
                .disabled(leaving)
            } else {
                Text("Deleting removes your profile, posts, votes, markups and ideas. It can't be undone.")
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

/// Settings, Display: the Trends tab can be turned off completely.
struct TabSettings: View {
    @AppStorage("loki.showTrends") private var showTrends = true
    @AppStorage("loki.swipeTipsSeen") private var swipeTipsSeen = false
    @AppStorage(HeaderFan.sideKey) private var headerSide = HeaderFan.Side.right.rawValue
    @AppStorage(LibraryView.aiSearchKey) private var aiSearch = true

    var body: some View {
        Card {
            SectionLabel(text: "Tabs")
            VStack(alignment: .leading, spacing: 6) {
                Text("Home and its buttons").font(LokiFont.uiBold(15)).foregroundStyle(Color.lokiInk)
                Picker("Home and its buttons", selection: $headerSide) {
                    ForEach(HeaderFan.Side.allCases) { Text($0.title).tag($0.rawValue) }
                }
                .pickerStyle(.segmented)
                Text(headerSide == HeaderFan.Side.corners.rawValue
                     ? "Home and Cite check on the left, Notifications and Settings on the right, always showing."
                     : "Tap Home to bring out Settings, Notifications and Cite check. Tap Home again to go home, or tap anywhere else to tuck them away.")
                    .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Toggle(isOn: $showTrends) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Show the Trends tab").font(LokiFont.uiBold(15)).foregroundStyle(Color.lokiInk)
                    Text("What the community writes about, agrees on and splits over. Turn it off and the menu goes back to Library, Write and My work.")
                        .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(Color.lokiAccent)
            Toggle(isOn: $aiSearch) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("✦ AI search help").font(LokiFont.uiBold(15)).foregroundStyle(Color.lokiInk)
                    Text("Apple's on-device model suggests related words, so Library search finds more of what you mean. Exact matches still come first, and it's labeled. Your search stays on this iPhone.")
                        .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(Color.lokiAccent)
            Button("Show the swipe tips again") { swipeTipsSeen = false }
                .font(LokiFont.ui(14))
                .disabled(!swipeTipsSeen)
        }
    }
}

/// Settings, Moderate: moderator mode puts Moderate in the menu in place of Trends.
struct ModeratorModeCard: View {
    @AppStorage("loki.moderatorMode") private var moderatorMode = true

    var body: some View {
        Card {
            Toggle(isOn: $moderatorMode) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Moderator mode").font(LokiFont.uiBold(15)).foregroundStyle(Color.lokiInk)
                    Text("On: Moderate sits in the menu where Trends was. Off: you see the app the way members do, with Trends.")
                        .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(Color.lokiAccent)
        }
    }
}
