import Foundation
import Observation
import Supabase

/// Notifications and private chats for the signed-in person.
@MainActor
@Observable
final class Inbox {
    var notifications: [AppNotification] = []
    var chats: [ChatThread] = []
    var loaded = false
    var error: String?

    var unreadNotifications: Int { notifications.filter(\.isUnread).count }
    var unreadChats: Int { Features.privateChat ? chats.filter { $0.unread || $0.needsMyAnswer }.count : 0 }
    var badge: Int { unreadNotifications + unreadChats }

    func load() async {
        do {
            async let n: [AppNotification] = supabase.from("notifications")
                .select("id,kind,title,body,post_id,thread_id,created_at,read_at")
                .order("created_at", ascending: false).limit(100).execute().value
            async let c: [ChatThread] = supabase.from("my_chats").select()
                .order("created_at", ascending: false).execute().value
            (notifications, chats) = try await (n, c)
            chats.sort { ($0.lastAt ?? $0.createdAt) > ($1.lastAt ?? $1.createdAt) }
            error = nil
        } catch {
            self.error = Friendly.message(error)
        }
        loaded = true
    }

    private struct ReadParam: Encodable, Sendable {
        let p_ids: [UUID]?
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: K.self)
            try c.encode(p_ids, forKey: .p_ids)   // null means "all"
        }
        enum K: String, CodingKey { case p_ids }
    }

    func markRead(_ ids: [UUID]? = nil) async {
        _ = try? await supabase.rpc("mark_notifications_read", params: ReadParam(p_ids: ids)).execute()
        let now = Date()
        for i in notifications.indices where ids == nil || ids!.contains(notifications[i].id) {
            if notifications[i].readAt == nil { notifications[i].readAt = now }
        }
    }

    // MARK: Chats

    private struct RequestParam: Encodable, Sendable {
        let p_post: UUID?; let p_user: UUID?; let p_text: String
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: K.self)
            try c.encode(p_post, forKey: .p_post)
            try c.encode(p_user, forKey: .p_user)
            try c.encode(p_text, forKey: .p_text)
        }
        enum K: String, CodingKey { case p_post, p_user, p_text }
    }
    private struct RespondParam: Encodable, Sendable { let p_thread: UUID; let p_accept: Bool }
    private struct SendParam: Encodable, Sendable { let p_thread: UUID; let p_text: String }
    private struct ThreadParam: Encodable, Sendable { let p_thread: UUID }
    private struct ReportParam: Encodable, Sendable { let p_thread: UUID; let p_reason: String; let p_note: String }

    /// Asks the author of a post (or a member) to chat. Returns the chat's id.
    func requestChat(post: UUID?, user: UUID?, note: String) async throws -> UUID {
        let id: UUID = try await supabase.rpc("request_chat", params: RequestParam(
            p_post: post, p_user: user, p_text: note.trimmingCharacters(in: .whitespacesAndNewlines))).execute().value
        Push.flush()
        await load()
        return id
    }

    func respond(_ thread: UUID, accept: Bool) async throws {
        try await supabase.rpc("respond_chat", params: RespondParam(p_thread: thread, p_accept: accept)).execute()
        Push.flush()
        await load()
    }

    func messages(in thread: UUID) async throws -> [ChatMessage] {
        try await supabase.from("chat_feed").select()
            .eq("thread_id", value: thread).order("created_at", ascending: true).execute().value
    }

    func send(_ text: String, in thread: UUID) async throws {
        try await supabase.rpc("send_message", params: SendParam(
            p_thread: thread, p_text: text.trimmingCharacters(in: .whitespacesAndNewlines))).execute()
        Push.flush()
    }

    func end(_ thread: UUID) async throws {
        try await supabase.rpc("end_chat", params: ThreadParam(p_thread: thread)).execute()
        await load()
    }

    func markChatRead(_ thread: UUID) async {
        _ = try? await supabase.rpc("mark_chat_read", params: ThreadParam(p_thread: thread)).execute()
        if let i = chats.firstIndex(where: { $0.id == thread }) { chats[i].unread = false }
    }

    func report(_ thread: UUID, reason: String, note: String) async throws {
        try await supabase.rpc("report_chat", params: ReportParam(p_thread: thread, p_reason: reason, p_note: note)).execute()
        await load()
    }
}
