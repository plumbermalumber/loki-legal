import Foundation
import Observation
import Supabase
import DeviceCheck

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
    /// Today's close split, the same for everyone (a new one each day).
    var contested: UUID?
    /// Posts with the most "sound" votes in the last 7 days, most first.
    var soundWeek: [SoundCount] = []
    /// One of this week's most sound posts for the home screen. A new one each time LOKI opens.
    var soundPick: UUID?
    /// Set when LOKI comes back to the front: the next refresh swaps in a new pick, without a blank moment.
    var newSoundPick = false

    struct SoundCount: Decodable, Sendable, Identifiable {
        let id: UUID
        let sound: Int
    }

    func post(_ id: UUID) -> Post? { posts.first { $0.id == id } }
    var mine: [Post] { posts.filter(\.isMine) }

    func refresh() async {
        // Offline, or still loading: show what LOKI saw last time, so it never opens blank.
        if posts.isEmpty, let saved = LibraryCache.load() {
            posts = saved.posts
            argumentOfTheDay = saved.argumentOfTheDay
            contested = saved.contested
            soundWeek = saved.soundWeek.map { SoundCount(id: $0, sound: 0) }
            if soundPick == nil { soundPick = saved.soundPick }
            loaded = true
        }
        do {
            posts = try await supabase
                .from("library").select()
                .order("created_at", ascending: false)
                .limit(500)
                .execute().value
            error = nil
            let aotd: UUID? = try? await supabase.rpc("argument_of_the_day").execute().value
            argumentOfTheDay = aotd
            // Falls back to the weekly pick until the database has the daily one.
            let today: UUID? = try? await supabase.rpc("contested_of_the_day").execute().value
            if let today {
                contested = today
            } else {
                let split: UUID? = try? await supabase.rpc("contested_of_the_week").execute().value
                contested = split
            }
            let week: [SoundCount]? = try? await supabase.rpc("most_sound_week").execute().value
            soundWeek = week ?? []
            let taken = [argumentOfTheDay, contested]
            let top = soundWeek.prefix(10).filter { s in !taken.contains(s.id) && post(s.id) != nil }
            if newSoundPick || soundPick == nil || !top.contains(where: { $0.id == soundPick }) {
                let others = top.filter { $0.id != soundPick }
                soundPick = (others.randomElement() ?? top.randomElement())?.id
                newSoundPick = false
            }
            LibraryCache.save(.init(posts: posts, argumentOfTheDay: argumentOfTheDay, contested: contested,
                                    soundWeek: soundWeek.map(\.id), soundPick: soundPick))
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

    // MARK: Challenge me and Surprise me

    enum Rating: String, CaseIterable, Identifiable {
        case any = "Any", sound = "Mostly sound", unsound = "Mostly not sound", split = "Split 50/50"
        var id: String { rawValue }
        func matches(_ p: Post) -> Bool {
            let total = p.soundCount + p.unsoundCount
            switch self {
            case .any: return true
            case .sound: return total >= 2 && Double(p.soundCount) / Double(total) >= 0.6
            case .unsound: return total >= 2 && Double(p.unsoundCount) / Double(total) >= 0.6
            case .split: return total >= 2 && abs(p.soundCount - p.unsoundCount) * 4 <= total
            }
        }
    }

    /// Someone else's post, picked at random from those that fit.
    /// `groups` can hold whole areas of law or specific topics.
    func randomPost(groups: Set<String> = [], kind: Post.Kind? = nil, rating: Rating = .any, from pool: [Post]? = nil) -> Post? {
        (pool ?? posts).filter { p in
            !p.isMine && !p.hidden && !p.unpublished &&
            (groups.isEmpty || Legal.matches(Array(groups), category: p.category)) &&
            (kind == nil || p.kind == kind) &&
            rating.matches(p)
        }.randomElement()
    }

    /// Every post that fits, shuffled (Challenge me shows them all, to scroll through).
    func randomPosts(groups: Set<String> = [], kind: Post.Kind? = nil, rating: Rating = .any, limit: Int = 30) -> [Post] {
        Array(posts.filter { p in
            !p.isMine && !p.hidden && !p.unpublished &&
            (groups.isEmpty || Legal.matches(Array(groups), category: p.category)) &&
            (kind == nil || p.kind == kind) &&
            rating.matches(p)
        }.shuffled().prefix(limit))
    }

    /// Posts that argue against this one.
    func challenges(of id: UUID) -> [Post] {
        posts.filter { $0.challengesID == id }.sorted { $0.soundCount > $1.soundCount }
    }

    struct Change: Decodable, Identifiable, Sendable {
        let original: String?
        let suggestion: String
        var id: String { (original ?? "") + suggestion }
    }

    /// Suggestions the author kept (Shaped by the community).
    func changes(_ id: UUID) async -> [Change] {
        (try? await supabase.rpc("post_changes", params: ViewParam(p_post: id)).execute().value) ?? []
    }

    /// Word-for-word copies of someone else's post are blocked (the server checks too).
    /// Rewording is always allowed. Returns the title of the post it matches, if any.
    func copiedFrom(_ draft: PostDraft) -> String? {
        let mine = Self.shingles(draft.body)
        guard mine.count >= 40 else { return nil }
        for p in posts where !p.isMine && p.id != draft.challenges {
            let theirs = Self.shingles(p.body)
            guard !theirs.isEmpty else { continue }
            let shared = mine.intersection(theirs).count
            if Double(shared) / Double(mine.count) >= 0.8 { return p.title }
        }
        return nil
    }

    private static func shingles(_ text: String) -> Set<String> {
        let words = text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
        guard words.count >= 8 else { return [] }
        return Set((0...(words.count - 8)).map { words[$0..<$0 + 8].joined(separator: " ") })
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
                Push.flush()   // tells the author (thumbs up, milestones) if they chose to hear
            } else {
                try await supabase.rpc("clear_vote", params: ClearVote(p_post: id)).execute()
            }
        } catch {
            if let j = posts.firstIndex(where: { $0.id == id }) { posts[j] = before }
            self.error = Friendly.message(error)
        }
    }

    // MARK: Whether my votes count

    struct VoterStatus: Decodable, Sendable {
        var counted = false
        var daysLeft = 0
        var deviceVerified = false
        var deviceRefused = false
        enum CodingKeys: String, CodingKey {
            case counted, daysLeft = "days_left", deviceVerified = "device_verified", deviceRefused = "device_refused"
        }
        init() {}
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            counted = c.value(.counted, false)
            daysLeft = c.value(.daysLeft, 0)
            deviceVerified = c.value(.deviceVerified, false)
            deviceRefused = c.value(.deviceRefused, false)
        }
    }

    var voter = VoterStatus()

    private struct DeviceRequest: Encodable, Sendable { let token: String; let env: String }

    /// Checks this iPhone with Apple (once per account), then reloads whether my votes count.
    func checkVoter() async {
        if let status: VoterStatus = try? await supabase.rpc("my_voter_status").execute().value { voter = status }
        guard !voter.deviceVerified, !voter.deviceRefused, DCDevice.current.isSupported,
              let token = try? await DCDevice.current.generateToken() else { return }
        #if DEBUG
        let env = "development"
        #else
        let env = "production"
        #endif
        _ = try? await supabase.functions.invoke("device", options: FunctionInvokeOptions(
            body: DeviceRequest(token: token.base64EncodedString(), env: env)))
        if let status: VoterStatus = try? await supabase.rpc("my_voter_status").execute().value { voter = status }
    }

    /// Plain words for why my votes aren't counting yet, or nil when they are.
    var voterNote: String? {
        if voter.counted { return nil }
        if voter.deviceRefused {
            return "Another account on this iPhone already votes, so yours are saved but don't count."
        }
        if voter.daysLeft > 0 {
            return "Your votes count in \(voter.daysLeft) day\(voter.daysLeft == 1 ? "" : "s"). New accounts wait a week, to keep ratings fair."
        }
        if !voter.deviceVerified {
            return "Your votes count once this iPhone is checked. One voting account per iPhone."
        }
        return nil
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

    private struct VotesParam: Encodable, Sendable { let p_post: UUID; let p_remove: Bool }

    /// action: "keep", "hide" or "restore".
    func decide(_ item: QueueItem, action: String, reason: String = "", note: String = "") async throws {
        if item.kind == "votes" {
            // Paused tiers: keep resumes it; hide removes the suspicious votes, then resumes it.
            try await supabase.rpc("review_votes", params: VotesParam(p_post: item.postID, p_remove: action == "hide")).execute()
            items.removeAll { $0.id == item.id }
            return
        }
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

/// The last Library LOKI loaded, kept on this iPhone so the app opens offline.
/// Only public posts and today's picks; removed when you sign out.
enum LibraryCache {
    struct Saved: Codable {
        var posts: [Post]
        var argumentOfTheDay: UUID?
        var contested: UUID?
        var soundWeek: [UUID]
        var soundPick: UUID?
    }

    private static var url: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("library.json")
    }

    static func load() -> Saved? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Saved.self, from: data)
    }

    static func save(_ saved: Saved) {
        guard let data = try? JSONEncoder().encode(saved) else { return }
        try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    static func clear() { try? FileManager.default.removeItem(at: url) }
}
