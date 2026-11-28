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
}
