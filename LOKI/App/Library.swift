import Foundation
import Observation
import Supabase

/// Everyone's arguments and bills, plus posting, revising and voting.
@MainActor
@Observable
final class Library {
    var posts: [Post] = []
    var loaded = false
    var error: String?
    /// Open edits others proposed to my posts.
    var pendingEdits: [ProposedEdit] = []
    var blocks: [BlockEntry] = []
    /// Today's argument of the day, the same for everyone.
    var argumentOfTheDay: UUID?

    func post(_ id: UUID) -> Post? { posts.first { $0.id == id } }
    var mine: [Post] { posts.filter(\.isMine) }

    func refresh() async {
        do {
            posts = try await supabase
                .from("library").select()
                .order("created_at", ascending: false)
                .limit(500)
                .execute().value
            error = nil
            let aotd: UUID? = try? await supabase.rpc("argument_of_the_day").execute().value
            argumentOfTheDay = aotd
            if mine.isEmpty {
                pendingEdits = []
            } else {
                pendingEdits = (try? await supabase
                    .from("post_edits").select()
                    .eq("on_my_post", value: true)
                    .eq("status", value: "open")
                    .order("created_at", ascending: false)
                    .execute().value) ?? []
            }
        } catch {
            self.error = Friendly.message(error)
        }
        loaded = true
    }

    // MARK: Writing

    private struct NewRow: Decodable { let id: UUID }

    /// Publishes a draft and returns the new post's id.
    func publish(_ draft: PostDraft) async throws -> UUID {
        let row: NewRow = try await supabase
            .from("posts")
            .insert(PostPayload(draft: draft, includeKind: true))
            .select("id")
            .single()
            .execute().value
        await refresh()
        return row.id
    }

    func update(_ id: UUID, with draft: PostDraft) async throws {
        try await supabase
            .from("posts")
            .update(PostPayload(draft: draft, includeKind: false))
            .eq("id", value: id)
            .execute()
        await refresh()
    }

    private struct ProgressUpdate: Encodable, Sendable { let in_progress: Bool }

    /// Mark a post finished, or back to work in progress.
    func setInProgress(_ id: UUID, _ value: Bool) async throws {
        try await supabase.from("posts").update(ProgressUpdate(in_progress: value)).eq("id", value: id).execute()
        if let i = posts.firstIndex(where: { $0.id == id }) { posts[i].inProgress = value }
    }

    private struct PublishUpdate: Encodable, Sendable { let unpublished: Bool }

    /// Take a post off the library (only you can see it) or put it back. Votes,
    /// comments and edits are kept and return with it.
    func setPublished(_ id: UUID, _ live: Bool) async throws {
        try await supabase.from("posts").update(PublishUpdate(unpublished: !live)).eq("id", value: id).execute()
        if let i = posts.firstIndex(where: { $0.id == id }) { posts[i].unpublished = !live }
    }

    private struct FeedbackParam: Encodable, Sendable { let p_kind: String; let p_body: String; let p_version: String }

    func sendFeedback(kind: String, body: String) async throws {
        let info = Bundle.main.infoDictionary
        let version = "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
        try await supabase.rpc("send_feedback", params: FeedbackParam(
            p_kind: kind, p_body: body.trimmingCharacters(in: .whitespacesAndNewlines), p_version: version)).execute()
    }

    private struct ViewParam: Encodable, Sendable { let p_post: UUID }

    /// Counts this reader once for the author. Never says who.
    func recordView(_ id: UUID) async {
        _ = try? await supabase.rpc("record_view", params: ViewParam(p_post: id)).execute()
    }

    func delete(_ id: UUID) async throws {
        try await supabase.from("posts").delete().eq("id", value: id).execute()
        posts.removeAll { $0.id == id }
    }

    // MARK: Voting

    private struct CastVote: Encodable, Sendable { let p_post: UUID; let p_sound: Bool }
    private struct ClearVote: Encodable, Sendable { let p_post: UUID }

    /// Sound (true), not sound (false), or take the vote back (nil). Shows the change right away.
    func vote(_ id: UUID, sound: Bool?) async {
        guard let i = posts.firstIndex(where: { $0.id == id }) else { return }
        error = nil
        let before = posts[i]
        var p = before
        if let old = p.myVote { if old { p.soundCount -= 1 } else { p.unsoundCount -= 1 } }
        if let new = sound { if new { p.soundCount += 1 } else { p.unsoundCount += 1 } }
        p.myVote = sound
        posts[i] = p
        do {
            if let sound {
                try await supabase.rpc("cast_vote", params: CastVote(p_post: id, p_sound: sound)).execute()
            } else {
                try await supabase.rpc("clear_vote", params: ClearVote(p_post: id)).execute()
            }
        } catch {
            if let j = posts.firstIndex(where: { $0.id == id }) { posts[j] = before }
            self.error = Friendly.message(error)
        }
    }

    // MARK: Flags and blocking

    private struct FlagParam: Encodable, Sendable { let p_kind: String; let p_id: UUID; let p_reason: String; let p_note: String }
    private struct BlockParam: Encodable, Sendable { let p_kind: String; let p_id: UUID }
    private struct UnblockParam: Encodable, Sendable { let p_block: UUID }

    func flag(_ target: Target, reason: String, note: String) async throws {
        try await supabase.rpc("flag_content", params: FlagParam(
            p_kind: target.kind, p_id: target.id, p_reason: reason,
            p_note: note.trimmingCharacters(in: .whitespacesAndNewlines))).execute()
        await refresh()
    }

    /// Hides everything this person writes, for you only. They aren't told.
    func block(authorOf target: Target) async throws {
        try await supabase.rpc("block_author", params: BlockParam(p_kind: target.kind, p_id: target.id)).execute()
        await refresh()
        await loadBlocks()
    }

    func loadBlocks() async {
        blocks = (try? await supabase.from("blocks").select("id,label,created_at")
            .order("created_at", ascending: false).execute().value) ?? []
    }

    func unblock(_ id: UUID) async throws {
        try await supabase.rpc("unblock", params: UnblockParam(p_block: id)).execute()
        blocks.removeAll { $0.id == id }
        await refresh()
    }
}

/// The moderator's queue: anything with open flags, and hidden posts revised since.
@MainActor
@Observable
final class ReviewQueue {
    var items: [QueueItem] = []
    var feedback: [FeedbackItem] = []
    var loaded = false
    var error: String?

    func load() async {
        do {
            items = try await supabase.from("review_queue").select()
                .order("latest", ascending: false).execute().value
            feedback = (try? await supabase.from("feedback_inbox").select()
                .order("created_at", ascending: false).execute().value) ?? []
            error = nil
        } catch {
            self.error = Friendly.message(error)
        }
        loaded = true
    }

    private struct ModerateParam: Encodable, Sendable {
        let p_kind: String; let p_id: UUID; let p_action: String; let p_reason: String; let p_note: String
    }

    /// action: "keep", "hide" or "restore".
    func decide(_ item: QueueItem, action: String, reason: String = "", note: String = "") async throws {
        try await supabase.rpc("moderate", params: ModerateParam(
            p_kind: item.kind, p_id: item.id, p_action: action, p_reason: reason,
            p_note: note.trimmingCharacters(in: .whitespacesAndNewlines))).execute()
        items.removeAll { $0.id == item.id }
        Push.flush()
    }

    private struct FeedbackID: Encodable, Sendable { let p_id: UUID }

    func markHandled(_ id: UUID) async {
        _ = try? await supabase.rpc("mark_feedback_handled", params: FeedbackID(p_id: id)).execute()
        feedback.removeAll { $0.id == id }
    }
}
