import Foundation
import Observation
import Supabase

/// The app's signed-in state, profile, and account actions.
@MainActor
@Observable
final class AppModel {
    enum Phase: Equatable {
        case loading
        case setupNeeded      // Config.swift still has placeholder values
        case signedOut
        case needsProfile     // signed in, no pen name yet
        case ready
        case failed(String)   // signed in but the profile could not load
    }

    var phase: Phase = .loading
    var userID: UUID?
    var email: String?
    var profile: Profile?
    var settings = ProfileSettings()
    var isModerator = false
    /// Shown on the sign-in screen when an emailed link fails.
    var linkError: String?

    private var started = false

    // MARK: Session

    func start() async {
        guard !started else { return }
        started = true
        guard Config.isConfigured else { phase = .setupNeeded; return }

        // Open straight away with the saved sign-in and profile, so LOKI works offline.
        // The live check below takes over once there's a connection.
        if let saved = supabase.auth.currentSession, let cached = ProfileCache.load(saved.user.id) {
            userID = saved.user.id
            email = saved.user.email
            profile = cached
            phase = .ready
        }
        // Never sit on a spinner: if the saved sign-in can't be checked soon, say why.
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(8))
            guard let self, self.phase == .loading else { return }
            self.phase = .failed(Friendly.offline)
        }

        for await change in supabase.auth.authStateChanges {
            switch change.event {
            case .initialSession:
                await restore(change.session)
            case .signedIn, .userUpdated, .tokenRefreshed:
                if let session = change.session {
                    if session.user.id != userID || phase != .ready {
                        await load(user: session.user)
                    }
                } else {
                    clear()
                }
            case .signedOut:
                clear()
            default:
                break
            }
        }
    }

    /// At launch: use the saved sign-in, refreshing it first if it has expired.
    private func restore(_ saved: Session?) async {
        guard let saved else { clear(); return }
        guard saved.isExpired else { await load(user: saved.user); return }
        do {
            let fresh = try await supabase.auth.session   // refreshes an expired session
            await load(user: fresh.user)
        } catch {
            let message = Friendly.message(error)
            if message == Friendly.offline {
                // Keep the saved sign-in. Already open from the saved profile? Stay open.
                if phase != .ready { phase = .failed(message) }   // "Try again" once back online
            } else {
                clear()                    // the sign-in is no longer valid
            }
        }
    }

    func retry() async {
        guard let session = try? await supabase.auth.session else { clear(); return }
        await load(user: session.user)
    }

    private func load(user: User) async {
        userID = user.id
        email = user.email
        do {
            let profiles: [Profile] = try await supabase
                .from("profiles").select()
                .eq("id", value: user.id)
                .execute().value
            let rows: [ProfileSettings] = try await supabase
                .from("profile_settings").select("ai_screening, delete_at, notify_edits, notify_comments, notify_messages, notify_daily")
                .eq("id", value: user.id)
                .execute().value
            profile = profiles.first
            if let p = profile { ProfileCache.save(p) }
            settings = rows.first ?? ProfileSettings()
            await loadNotifyPrefs()
            let moderator: Bool? = try? await supabase.rpc("is_moderator").execute().value
            isModerator = moderator ?? false
            phase = profile == nil ? .needsProfile : .ready
        } catch {
            // Offline with a saved profile: keep LOKI open; it catches up when back online.
            if phase == .ready, profile != nil, Friendly.message(error) == Friendly.offline { return }
            if let cached = ProfileCache.load(user.id), Friendly.message(error) == Friendly.offline {
                profile = cached
                phase = .ready
                return
            }
            phase = .failed(Friendly.message(error))
        }
    }

    private func clear() {
        ProfileCache.clear()
        LibraryCache.clear()
        userID = nil
        email = nil
        profile = nil
        settings = ProfileSettings()
        notifyPrefs = [:]
        isModerator = false
        phase = .signedOut
    }

    // MARK: Sign-in with an emailed link

    /// Where the emailed link sends people: back into LOKI on this iPhone.
    /// Must also be listed in Supabase under Authentication > URL Configuration > Redirect URLs.
    static let authCallback = URL(string: "loki-legal://auth-callback")!

    func sendLink(to email: String) async throws {
        linkError = nil
        try await supabase.auth.signInWithOTP(email: email, redirectTo: Self.authCallback, shouldCreateUser: true)
    }

    /// Called when the link in the email opens the app.
    func handleOpenURL(_ url: URL) async {
        guard Config.isConfigured, url.scheme == Self.authCallback.scheme, url.host != "post" else { return }
        if phase == .ready {
            // Already signed in: this is an email-change confirmation link.
            _ = try? await supabase.auth.session(from: url)
            if let user = try? await supabase.auth.user() { email = user.email }
            return
        }
        do {
            _ = try await supabase.auth.session(from: url)
            linkError = nil
            // authStateChanges delivers .signedIn and loads the profile.
        } catch {
            linkError = "That link didn't work. It may have expired, been used already, or been opened on another device. Send a new one from this iPhone."
        }
    }

    func signOut() async {
        await Push.unregister()
        Push.scheduleDaily(false)
        try? await supabase.auth.signOut()
        Vault.wipe()
        AppLock.shared.signedOut()
        Saved.shared.clear()
        clear()
    }

    /// Supabase emails a confirmation link to both the old and the new address.
    /// The change happens once both links are opened.
    func changeEmail(to newEmail: String) async throws {
        let e = newEmail.trimmingCharacters(in: .whitespacesAndNewlines)
        _ = try await supabase.auth.update(user: UserAttributes(email: e), redirectTo: Self.authCallback)
    }

    // MARK: Profile

    func save(_ updated: Profile) async throws {
        var p = updated
        p.penName = p.penName.trimmingCharacters(in: .whitespacesAndNewlines)
        // Bios were removed from LOKI; saving clears any old one.
        p.bio = ""
        p.bioAI = false
        try await supabase.from("profiles").upsert(p).execute()
        profile = p
        ProfileCache.save(p)
        phase = .ready
    }

    func setAIScreening(_ on: Bool) async throws {
        guard let id = userID else { return }
        let before = settings.aiScreening
        settings.aiScreening = on   // show the change right away
        do {
            try await supabase.from("profile_settings")
                .update(["ai_screening": on])
                .eq("id", value: id)
                .execute()
        } catch {
            settings.aiScreening = before
            throw error
        }
    }

    // MARK: Notifications

    // MARK: Notification choices: each channel, each kind

    enum Channel: String, CaseIterable, Identifiable {
        case app, push
        var id: String { rawValue }
        var title: String {
            switch self {
            case .app: "In LOKI"
            case .push: "Lock screen and Notification Center"
            }
        }
        var detail: String {
            switch self {
            case .app: "The list behind the bell, inside the app."
            case .push: "Alerts on this iPhone, even when LOKI is closed."
            }
        }
        var symbol: String {
            switch self {
            case .app: "bell"
            case .push: "iphone.radiowaves.left.and.right"
            }
        }
    }

    enum NotifyType: String, CaseIterable, Identifiable {
        case markups, suggestions, votes, milestones, daily
        var id: String { rawValue }
        var title: String {
            switch self {
            case .markups: "Markups on your posts"
            case .suggestions: "Your suggestion was used"
            case .votes: "Thumbs up"
            case .milestones: "Milestones"
            case .daily: "Argument of the day"
            }
        }
        var detail: String {
            switch self {
            case .markups: "When someone reviews your argument or bill"
            case .suggestions: "When an author uses a change you suggested"
            case .votes: "When readers find your post sound (gathered, never one by one)"
            case .milestones: "Reaching a verified tier, or being used in court"
            case .daily: "Each morning around 9"
            }
        }
        var symbol: String {
            switch self {
            case .markups: "pencil.and.list.clipboard"
            case .suggestions: "checkmark.seal"
            case .votes: "hand.thumbsup"
            case .milestones: "rosette"
            case .daily: "sun.max"
            }
        }
    }

    var notifyPrefs: [String: [String: Bool]] = [:]

    /// Whether a channel (type "all") or one kind on it is on. Everything is on unless turned off.
    func wants(_ channel: Channel, _ type: String) -> Bool {
        notifyPrefs[channel.rawValue]?[type] ?? true
    }

    func isOn(_ channel: Channel, _ type: NotifyType) -> Bool {
        wants(channel, "all") && wants(channel, type.rawValue)
    }

    var dailyReminder: Bool { isOn(.push, .daily) }

    private struct PrefParam: Encodable, Sendable { let p_channel: String; let p_type: String; let p_on: Bool }

    func loadNotifyPrefs() async {
        if let prefs: [String: [String: Bool]] = try? await supabase.rpc("my_notify_prefs").execute().value {
            notifyPrefs = prefs
        }
        Push.scheduleDaily(dailyReminder)
    }

    /// Shows the change right away, then saves it; puts it back if saving fails.
    func setNotify(_ channel: Channel, _ type: String, _ on: Bool) async {
        let before = notifyPrefs
        notifyPrefs[channel.rawValue, default: [:]][type] = on
        Push.scheduleDaily(dailyReminder)
        do {
            let saved: [String: [String: Bool]] = try await supabase
                .rpc("set_notify_pref", params: PrefParam(p_channel: channel.rawValue, p_type: type, p_on: on))
                .execute().value
            notifyPrefs = saved
        } catch {
            notifyPrefs = before
        }
        Push.scheduleDaily(dailyReminder)
    }

    /// Every channel off (or back on) at once.
    func setEverything(_ on: Bool) async {
        for c in Channel.allCases {
            await setNotify(c, "all", on)
        }
    }

    var everythingOff: Bool { Channel.allCases.allSatisfy { !wants($0, "all") } }

    // MARK: Leaving

    /// Removes the account and everything it owns right away.
    func deleteNow() async throws {
        await Push.unregister()
        Push.scheduleDaily(false)
        try await supabase.rpc("delete_my_account").execute()
        try? await supabase.auth.signOut(scope: .local)
        Vault.wipe()
        clear()
    }

    /// The server deletes the account in 30 days, even if the app is never opened again.
    func scheduleDeletion() async throws {
        try await supabase.rpc("schedule_my_deletion").execute()
        await reloadSettings()
    }

    func cancelDeletion() async throws {
        try await supabase.rpc("cancel_my_deletion").execute()
        settings.deleteAt = nil
    }

    private func reloadSettings() async {
        guard let id = userID else { return }
        if let rows: [ProfileSettings] = try? await supabase
            .from("profile_settings").select("ai_screening, delete_at, notify_edits, notify_comments, notify_messages, notify_daily")
            .eq("id", value: id)
            .execute().value, let s = rows.first {
            settings = s
        }
    }
}

/// Turns errors into short, plain sentences.
enum Friendly {
    static let offline = "You seem to be offline. Check your connection and try again."

    static func message(_ error: Error) -> String {
        let text = String(describing: error).lowercased()
        if text.contains("offline") || text.contains("network connection") || text.contains("timed out") {
            return offline
        }
        if text.contains("rate") && text.contains("limit") || text.contains("429") {
            return "Too many sign-in emails were sent for now. Wait a bit, then try again."
        }
        if text.contains("vote on your own") { return "You can't vote on your own post." }
        if text.contains("keeps its label") { return "An AI-assisted post keeps its label." }
        if text.contains("check constraint") || text.contains("23514") {
            return "Something in the post is too short or too long. Check each field and try again."
        }
        if text.contains("post not found") || text.contains("not found") { return "That's no longer available." }
        for known in ["You already flagged this.", "You can't flag your own writing.", "You can't block yourself.",
                      "This edit is no longer open.", "Only the author can accept edits.", "Only the author can choose the pick.",
                      "To change your own post, revise it.", "The edit doesn't change anything.",
                      "You already have 3 open edits on this post.", "Moderators only.",
                      "That's 50 votes today. You can vote again tomorrow."] where text.contains(known.lowercased()) {
            return known
        }
        return "Something went wrong. Please try again."
    }
}

/// Your profile, kept on this iPhone so LOKI opens without a connection. Removed when you sign out.
enum ProfileCache {
    private static let key = "loki.profileCache"

    static func load(_ user: UUID) -> Profile? {
        guard let data = UserDefaults.standard.data(forKey: key),
              let p = try? JSONDecoder().decode(Profile.self, from: data), p.id == user else { return nil }
        return p
    }

    static func save(_ p: Profile) {
        if let data = try? JSONEncoder().encode(p) { UserDefaults.standard.set(data, forKey: key) }
    }

    static func clear() { UserDefaults.standard.removeObject(forKey: key) }
}
