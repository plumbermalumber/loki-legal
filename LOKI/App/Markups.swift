import Foundation
import Observation
import Supabase

/// Switches for features that are off for now. Their code and data are kept.
enum Features {
    /// Public Discussion, The best case against, and full-text proposed edits.
    static let publicForum = false
    /// Private one-to-one chat.
    static let privateChat = false
}

/// Markups for one post: the ones I wrote, or (for the author) everyone's.
@MainActor
@Observable
final class MarkupStore {
    let postID: UUID
    let isAuthor: Bool
    var markups: [Markup] = []
    var loaded = false
    var error: String?

    init(postID: UUID, isAuthor: Bool) {
        self.postID = postID
        self.isAuthor = isAuthor
    }

    var open: [Markup] { markups.filter(\.isOpen) }

    func load() async {
        do {
            markups = try await supabase.from(isAuthor ? "markups_on_mine" : "my_markups").select()
                .eq("post_id", value: postID).order("created_at", ascending: true).execute().value
            error = nil
        } catch {
            self.error = Friendly.message(error)
        }
        loaded = true
    }

    private struct AddParam: Encodable, Sendable {
        let p_post: UUID; let p_anchor: String?; let p_index: Int?; let p_note: String; let p_suggestion: String?
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: K.self)
            try c.encode(p_post, forKey: .p_post)
            try c.encode(p_anchor, forKey: .p_anchor)
            try c.encode(p_index, forKey: .p_index)
            try c.encode(p_note, forKey: .p_note)
            try c.encode(p_suggestion, forKey: .p_suggestion)
        }
        enum K: String, CodingKey { case p_post, p_anchor, p_index, p_note, p_suggestion }
    }
    private struct IDParam: Encodable, Sendable { let p_markup: UUID }

    func add(anchor: String?, index: Int?, note: String, suggestion: String?) async throws {
        let s = suggestion?.trimmingCharacters(in: .whitespacesAndNewlines)
        try await supabase.rpc("add_markup", params: AddParam(
            p_post: postID, p_anchor: anchor, p_index: index,
            p_note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            p_suggestion: (s?.isEmpty ?? true) || s == anchor ? nil : s)).execute()
        Push.flush()
        await load()
    }

    func delete(_ id: UUID) async throws {
        try await supabase.rpc("delete_markup", params: IDParam(p_markup: id)).execute()
        await load()
    }

    func accept(_ id: UUID) async throws {
        try await supabase.rpc("accept_markup", params: IDParam(p_markup: id)).execute()
        Push.flush()
        await load()
    }

    func dismiss(_ id: UUID) async throws {
        try await supabase.rpc("dismiss_markup", params: IDParam(p_markup: id)).execute()
        await load()
    }

    func blockReviewer(_ id: UUID) async throws {
        try await supabase.rpc("block_reviewer", params: IDParam(p_markup: id)).execute()
        await load()
    }
}
