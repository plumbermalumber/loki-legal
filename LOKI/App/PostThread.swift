import Foundation
import Observation
import Supabase

/// Everything attached to one post: discussion, counterarguments, proposed edits with
/// their talk, and version history.
@MainActor
@Observable
final class PostThread {
    let postID: UUID
    var comments: [Comment] = []
    var edits: [ProposedEdit] = []
    var history: [HistoryEntry] = []
    var courtUses: [CourtUse] = []
    var loaded = false
    var error: String?

    init(postID: UUID) { self.postID = postID }

    var discussion: [Comment] { comments.filter { !$0.isCounter && $0.editID == nil } }
    var counters: [Comment] { comments.filter(\.isCounter) }
    var openEdits: [ProposedEdit] { edits.filter(\.isOpen) }
    var closedEdits: [ProposedEdit] { edits.filter { !$0.isOpen } }
    func talk(for edit: UUID) -> [Comment] { comments.filter { $0.editID == edit } }

    func load() async {
        do {
            async let c: [Comment] = supabase.from("post_comments").select()
                .eq("post_id", value: postID).order("created_at", ascending: true).execute().value
            async let e: [ProposedEdit] = supabase.from("post_edits").select()
                .eq("post_id", value: postID).order("created_at", ascending: false).execute().value
            async let h: [HistoryEntry] = supabase.from("post_history").select("post_id,version,title,thesis,body,replaced_at,edit_id,replaced_by_edit_author")
                .eq("post_id", value: postID).order("version", ascending: false).execute().value
            async let u: [CourtUse] = supabase.from("post_court_uses").select()
                .eq("post_id", value: postID).order("created_at", ascending: false).execute().value
            (comments, edits, history, courtUses) = try await (c, e, h, u)
            error = nil
        } catch {
            self.error = Friendly.message(error)
        }
        loaded = true
    }

    // MARK: Writing

    private struct AddComment: Encodable, Sendable {
        let p_post: UUID; let p_edit: UUID?; let p_kind: String; let p_body: String; let p_ai: Bool
        // Always send p_edit, even when empty, so the database finds the function.
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: K.self)
            try c.encode(p_post, forKey: .p_post)
            try c.encode(p_edit, forKey: .p_edit)
            try c.encode(p_kind, forKey: .p_kind)
            try c.encode(p_body, forKey: .p_body)
            try c.encode(p_ai, forKey: .p_ai)
        }
        enum K: String, CodingKey { case p_post, p_edit, p_kind, p_body, p_ai }
    }

    func addComment(_ body: String, kind: String = "comment", edit: UUID? = nil, ai: Bool) async throws {
        try await supabase.rpc("add_comment", params: AddComment(
            p_post: postID, p_edit: edit, p_kind: kind,
            p_body: body.trimmingCharacters(in: .whitespacesAndNewlines), p_ai: ai)).execute()
        Push.flush()
        await load()
    }

    private struct SeenParam: Encodable, Sendable { let p_comment: UUID; let p_seen: Bool }

    /// The post's author marks a comment as seen, so its writer knows.
    func markSeen(_ comment: UUID, seen: Bool) async throws {
        try await supabase.rpc("mark_comment_seen", params: SeenParam(p_comment: comment, p_seen: seen)).execute()
        if let i = comments.firstIndex(where: { $0.id == comment }) { comments[i].seenByAuthor = seen }
        Push.flush()
    }

    private struct CourtParam: Encodable, Sendable {
        let p_post: UUID; let p_court: String; let p_decided: String; let p_result: String; let p_url: String; let p_public: Bool
    }
    private struct CourtIDParam: Encodable, Sendable { let p_id: UUID }

    func reportCourtUse(court: String, decided: String, result: String, url: String) async throws {
        try await supabase.rpc("add_court_use", params: CourtParam(
            p_post: postID, p_court: court, p_decided: decided, p_result: result,
            p_url: url.trimmingCharacters(in: .whitespacesAndNewlines), p_public: true)).execute()
        Push.flush()
        await load()
    }

    func deleteCourtUse(_ id: UUID) async throws {
        try await supabase.rpc("delete_court_use", params: CourtIDParam(p_id: id)).execute()
        await load()
    }

    private struct CommentParam: Encodable, Sendable { let p_comment: UUID }
    private struct EditParam: Encodable, Sendable { let p_edit: UUID }

    func deleteComment(_ id: UUID) async throws {
        try await supabase.rpc("delete_comment", params: CommentParam(p_comment: id)).execute()
        await load()
    }

    private struct PinParam: Encodable, Sendable {
        let p_post: UUID; let p_comment: UUID?
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: K.self)
            try c.encode(p_post, forKey: .p_post)
            try c.encode(p_comment, forKey: .p_comment)   // null clears the pick
        }
        enum K: String, CodingKey { case p_post, p_comment }
    }

    func pin(_ comment: UUID?) async throws {
        try await supabase.rpc("pin_counter", params: PinParam(p_post: postID, p_comment: comment)).execute()
    }

    private struct ProposeParam: Encodable, Sendable {
        let p_post: UUID; let p_body: String; let p_note: String; let p_ai: Bool
    }

    func proposeEdit(body: String, note: String, ai: Bool) async throws {
        try await supabase.rpc("propose_edit", params: ProposeParam(
            p_post: postID, p_body: body, p_note: note.trimmingCharacters(in: .whitespacesAndNewlines), p_ai: ai)).execute()
        Push.flush()
        await load()
    }

    func accept(_ edit: UUID) async throws {
        try await supabase.rpc("accept_edit", params: EditParam(p_edit: edit)).execute()
        Push.flush()
        await load()
    }

    func decline(_ edit: UUID) async throws {
        try await supabase.rpc("decline_edit", params: EditParam(p_edit: edit)).execute()
        Push.flush()
        await load()
    }

    func withdraw(_ edit: UUID) async throws {
        try await supabase.rpc("withdraw_edit", params: EditParam(p_edit: edit)).execute()
        await load()
    }
}
