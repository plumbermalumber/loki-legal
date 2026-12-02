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
                phase = .failed(message)   // keep the saved sign-in; "Try again" once back online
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
            settings = rows.first ?? ProfileSettings()
            let moderator: Bool? = try? await supabase.rpc("is_moderator").execute().value
            isModerator = moderator ?? false
            phase = profile == nil ? .needsProfile : .ready
        } catch {
            phase = .failed(Friendly.message(error))
        }
    }

    private func clear() {
        userID = nil
        email = nil
        profile = nil
        settings = ProfileSettings()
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
        clear()
    }

    // MARK: Profile

    func save(_ updated: Profile) async throws {
        var p = updated
        p.penName = p.penName.trimmingCharacters(in: .whitespacesAndNewlines)
        p.bio = p.bio.trimmingCharacters(in: .whitespacesAndNewlines)
        try await supabase.from("profiles").upsert(p).execute()
        profile = p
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

    enum NotifyKind: String { case edits = "notify_edits", comments = "notify_comments", messages = "notify_messages", daily = "notify_daily" }

    func setNotify(_ kind: NotifyKind, _ on: Bool) async {
        guard let id = userID else { return }
        switch kind {
        case .edits: settings.notifyEdits = on
        case .comments: settings.notifyComments = on
        case .messages: settings.notifyMessages = on
        case .daily: settings.notifyDaily = on; Push.scheduleDaily(on)
        }
        _ = try? await supabase.from("profile_settings").update([kind.rawValue: on]).eq("id", value: id).execute()
    }

    // MARK: Leaving

    /// Removes the account and everything it owns right away.
    func deleteNow() async throws {
        await Push.unregister()
        Push.scheduleDaily(false)
        try await supabase.rpc("delete_my_account").execute()
        try? await supabase.auth.signOut(scope: .local)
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
