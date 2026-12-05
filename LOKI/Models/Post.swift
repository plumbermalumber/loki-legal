import Foundation

/// An argument or bill as readers see it (from the database's "library" view).
struct Post: Identifiable, Hashable, Sendable, Decodable {
    enum Kind: String, Codable, Sendable, CaseIterable {
        case argument, bill
        var label: String { self == .bill ? "Bill" : "Argument" }
    }

    let id: UUID
    var kind: Kind
    var title: String
    var category: String
    var jurisdictionLevel: String
    var jurisdictionPlace: String
    var lawType: String
    var lawName: String
    var thesis: String
    var body: String
    var citations: [String]
    var aiAssisted: Bool
    /// Written without AI, but the author accepted spelling or grammar fixes from Theodore.
    var aiProofread: Bool = false
    var authorAttests: Bool
    var anonymous: Bool
    var singleSubject: Bool
    var version: Int
    var createdAt: Date
    var updatedAt: Date
    var authorID: UUID?
    var authorName: String?
    var authorRole: String?
    var isMine: Bool
    var soundCount: Int
    var unsoundCount: Int
    var myVote: Bool?
    var hidden: Bool
    var pinnedCounterID: UUID?
    var modNote: String
    var commentCount: Int
    var counterCount: Int
    var openEditCount: Int
    var acceptedEditCount: Int
    var myFlagged: Bool
    var inProgress: Bool
    /// Only filled in for the author (and moderators).
    var viewCount: Int?
    var unpublished: Bool
    var courtUseCount: Int
    var acceptedMarkupCount: Int
    /// Votes saved but not yet counting toward tiers (newer accounts, unchecked phones).
    var waitingVoteCount: Int
    /// A burst of votes from newer accounts paused the tier until a moderator looks.
    var tierPaused: Bool
    /// Only filled in for the author.
    var openMarkupCount: Int?
    /// When this post argues against another one (Challenge me).
    var challengesID: UUID?
    var challengesTitle: String?
    /// How many posts argue against this one.
    var challengeCount: Int
    /// The author asked for votes only: no markups or suggested edits.
    var votesOnly: Bool
    /// The author shows the community suggestions they kept (on unless turned off).
    var showChanges: Bool

    enum CodingKeys: String, CodingKey {
        case id, kind, title, category, thesis, body, citations, anonymous, version
        case jurisdictionLevel = "jurisdiction_level"
        case jurisdictionPlace = "jurisdiction_place"
        case lawType = "law_type"
        case lawName = "law_name"
        case aiAssisted = "ai_assisted"
        case aiProofread = "ai_proofread"
        case authorAttests = "author_attests"
        case singleSubject = "single_subject"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case authorID = "author_id"
        case authorName = "author_name"
        case authorRole = "author_role"
        case isMine = "is_mine"
        case soundCount = "sound_count"
        case unsoundCount = "unsound_count"
        case myVote = "my_vote"
        case hidden
        case pinnedCounterID = "pinned_counter_id"
        case modNote = "mod_note"
        case commentCount = "comment_count"
        case counterCount = "counter_count"
        case openEditCount = "open_edit_count"
        case acceptedEditCount = "accepted_edit_count"
        case myFlagged = "my_flagged"
        case inProgress = "in_progress"
        case viewCount = "view_count"
        case unpublished
        case courtUseCount = "court_use_count"
        case acceptedMarkupCount = "accepted_markup_count"
        case waitingVoteCount = "waiting_vote_count"
        case tierPaused = "tier_paused"
        case openMarkupCount = "open_markup_count"
        case challengesID = "challenges_id"
        case challengesTitle = "challenges_title"
        case challengeCount = "challenge_count"
        case votesOnly = "votes_only"
        case showChanges = "show_changes"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        kind = (try? c.decode(Kind.self, forKey: .kind)) ?? .argument
        title = try c.decode(String.self, forKey: .title)
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? ""
        jurisdictionLevel = try c.decodeIfPresent(String.self, forKey: .jurisdictionLevel) ?? ""
        jurisdictionPlace = try c.decodeIfPresent(String.self, forKey: .jurisdictionPlace) ?? ""
        lawType = try c.decodeIfPresent(String.self, forKey: .lawType) ?? ""
        lawName = try c.decodeIfPresent(String.self, forKey: .lawName) ?? ""
        thesis = try c.decodeIfPresent(String.self, forKey: .thesis) ?? ""
        body = try c.decodeIfPresent(String.self, forKey: .body) ?? ""
        citations = try c.decodeIfPresent([String].self, forKey: .citations) ?? []
        aiAssisted = try c.decodeIfPresent(Bool.self, forKey: .aiAssisted) ?? false
        aiProofread = try c.decodeIfPresent(Bool.self, forKey: .aiProofread) ?? false
        authorAttests = try c.decodeIfPresent(Bool.self, forKey: .authorAttests) ?? false
        anonymous = try c.decodeIfPresent(Bool.self, forKey: .anonymous) ?? false
        singleSubject = try c.decodeIfPresent(Bool.self, forKey: .singleSubject) ?? false
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        createdAt = Self.date(c, .createdAt)
        updatedAt = Self.date(c, .updatedAt)
        authorID = try c.decodeIfPresent(UUID.self, forKey: .authorID)
        authorName = try c.decodeIfPresent(String.self, forKey: .authorName)
        authorRole = try c.decodeIfPresent(String.self, forKey: .authorRole)
        isMine = try c.decodeIfPresent(Bool.self, forKey: .isMine) ?? false
        soundCount = try c.decodeIfPresent(Int.self, forKey: .soundCount) ?? 0
        unsoundCount = try c.decodeIfPresent(Int.self, forKey: .unsoundCount) ?? 0
        myVote = try c.decodeIfPresent(Bool.self, forKey: .myVote)
        hidden = c.value(.hidden, false)
        pinnedCounterID = c.optional(.pinnedCounterID)
        modNote = c.value(.modNote, "")
        commentCount = c.value(.commentCount, 0)
        counterCount = c.value(.counterCount, 0)
        openEditCount = c.value(.openEditCount, 0)
        acceptedEditCount = c.value(.acceptedEditCount, 0)
        myFlagged = c.value(.myFlagged, false)
        inProgress = c.value(.inProgress, false)
        viewCount = c.optional(.viewCount)
        unpublished = c.value(.unpublished, false)
        courtUseCount = c.value(.courtUseCount, 0)
        acceptedMarkupCount = c.value(.acceptedMarkupCount, 0)
        waitingVoteCount = c.value(.waitingVoteCount, 0)
        tierPaused = c.value(.tierPaused, false)
        openMarkupCount = c.optional(.openMarkupCount)
        challengesID = c.optional(.challengesID)
        challengesTitle = c.optional(.challengesTitle)
        challengeCount = c.value(.challengeCount, 0)
        votesOnly = c.value(.votesOnly, false)
        showChanges = c.value(.showChanges, true)
    }

    private static func date(_ c: KeyedDecodingContainer<CodingKeys>, _ key: CodingKeys) -> Date {
        if let s = try? c.decodeIfPresent(String.self, forKey: key), let d = Timestamp.parse(s) { return d }
        return (try? c.decodeIfPresent(Date.self, forKey: key)) ?? Date()
    }

    // MARK: Derived

    var totalVotes: Int { soundCount + unsoundCount }

    /// Verification tiers: at least 70% of votes must be Sound at every tier.
    enum Tier: Int, Comparable {
        case verified = 10, bronze = 25, silver = 50, gold = 100, platinum = 250
        static func < (a: Tier, b: Tier) -> Bool { a.rawValue < b.rawValue }
        var label: String {
            switch self {
            case .verified: "Community verified"
            case .bronze: "Bronze verified"
            case .silver: "Silver verified"
            case .gold: "Gold verified"
            case .platinum: "Platinum verified"
            }
        }
    }

    var tier: Tier? {
        guard !tierPaused, totalVotes > 0, Double(soundCount) >= 0.7 * Double(totalVotes) else { return nil }
        return [Tier.platinum, .gold, .silver, .bronze, .verified].first { totalVotes >= $0.rawValue }
    }

    var communityVerified: Bool { tier != nil }

    /// Same formula as the prototype: accepted edits count most, then net sound votes,
    /// discussion and revisions.
    var refineScore: Double {
        Double(acceptedEditCount + acceptedMarkupCount) * 3
            + Double(soundCount - unsoundCount)
            + Double(commentCount + counterCount) * 0.5
            + Double(version - 1) * 0.5
    }

    var byline: String {
        if anonymous { return isMine ? "Anonymous (you)" : "Anonymous" }
        return authorName ?? "A member"
    }

    var whereLine: String {
        [jurisdictionLevel, jurisdictionPlace].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var group: String { Legal.group(of: category) }
}

/// What the author is writing. Saved on the iPhone while in progress.
struct PostDraft: Codable, Equatable, Sendable {
    var kind: Post.Kind = .argument
    var aiAssisted: Bool? = nil          // must be answered before posting
    var title = ""
    var category = ""
    var level = ""
    var court = ""
    var state = ""
    var city = ""
    var nation = ""
    var lawType = ""
    var lawName = ""
    var thesis = ""
    var body = ""
    var citationsText = ""
    var anonymous = false
    var attests = false
    var singleSubject = false
    var inProgress = false
    /// Theodore helped with this draft, so it must stay AI-assisted.
    var theodoreUsed = false
    /// The post this one argues against (from Challenge me), set once when posting.
    var challenges: UUID?
    var challengesTitle = ""
    var votesOnly = false
    var showChanges = true
    /// The author accepted a spelling or grammar fix from Theodore. Can't be undone.
    var aiProofread = false

    init() {}

    enum CodingKeys: String, CodingKey {
        case kind, aiAssisted, title, category, level, court, state, city, nation, lawType, lawName
        case thesis, body, citationsText, anonymous, attests, singleSubject, inProgress, theodoreUsed
        case challenges, challengesTitle, votesOnly, showChanges, aiProofread
    }

    /// Reads drafts saved by earlier versions of the app, filling in anything new.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = c.value(.kind, Post.Kind.argument)
        aiAssisted = c.optional(.aiAssisted)
        title = c.value(.title, "")
        category = c.value(.category, "")
        level = c.value(.level, "")
        court = c.value(.court, "")
        state = c.value(.state, "")
        city = c.value(.city, "")
        nation = c.value(.nation, "")
        lawType = c.value(.lawType, "")
        lawName = c.value(.lawName, "")
        thesis = c.value(.thesis, "")
        body = c.value(.body, "")
        citationsText = c.value(.citationsText, "")
        anonymous = c.value(.anonymous, false)
        attests = c.value(.attests, false)
        singleSubject = c.value(.singleSubject, false)
        inProgress = c.value(.inProgress, false)
        theodoreUsed = c.value(.theodoreUsed, false)
        challenges = c.optional(.challenges)
        challengesTitle = c.value(.challengesTitle, "")
        votesOnly = c.value(.votesOnly, false)
        showChanges = c.value(.showChanges, true)
        aiProofread = c.value(.aiProofread, false)
    }

    /// Start from a published post, for revising it.
    init(from post: Post) {
        kind = post.kind
        aiAssisted = post.aiAssisted
        title = post.title
        category = post.category
        level = post.jurisdictionLevel
        switch post.jurisdictionLevel {
        case "Federal": court = post.jurisdictionPlace
        case "State": state = post.jurisdictionPlace
        case "Local":
            if let comma = post.jurisdictionPlace.range(of: ", ", options: .backwards) {
                city = String(post.jurisdictionPlace[..<comma.lowerBound])
                state = String(post.jurisdictionPlace[comma.upperBound...])
            } else {
                city = post.jurisdictionPlace
            }
        case "Tribal": nation = post.jurisdictionPlace
        default: break
        }
        lawType = post.lawType
        lawName = post.lawName
        thesis = post.thesis
        body = post.body
        citationsText = post.citations.joined(separator: "\n")
        anonymous = post.anonymous
        attests = post.authorAttests
        singleSubject = post.singleSubject
        inProgress = post.inProgress
        votesOnly = post.votesOnly
        showChanges = post.showChanges
        aiProofread = post.aiProofread
    }

    /// A new argument against a post, ready to write (Challenge me).
    static func challenging(_ post: Post) -> PostDraft {
        var d = PostDraft()
        d.kind = .argument
        d.challenges = post.id
        d.challengesTitle = post.title
        d.title = "Against: " + post.title
        d.category = post.category
        d.level = post.jurisdictionLevel
        switch post.jurisdictionLevel {
        case "Federal": d.court = post.jurisdictionPlace
        case "State": d.state = post.jurisdictionPlace
        case "Tribal": d.nation = post.jurisdictionPlace
        case "Local": d.city = post.jurisdictionPlace
        default: break
        }
        d.lawType = post.lawType
        d.lawName = post.lawName
        return d
    }

    var isEmpty: Bool {
        [title, thesis, body, lawName, citationsText].allSatisfy { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    var place: String {
        switch level {
        case "Federal": return court
        case "State": return state
        case "Local": return [city.trimmingCharacters(in: .whitespaces), state].filter { !$0.isEmpty }.joined(separator: ", ")
        case "Tribal": return nation.trimmingCharacters(in: .whitespaces)
        default: return ""
        }
    }

    var citations: [String] {
        citationsText.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private func trimmed(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The first thing that would stop this from posting, in plain words.
    var problem: String? {
        let bill = kind == .bill
        if aiAssisted == nil { return "Choose AI-assisted or Written without AI." }
        if !(5...140).contains(trimmed(title).count) { return bill ? "Give the bill a short title (5 to 140 characters)." : "Add a title (5 to 140 characters)." }
        if category.isEmpty { return "Choose a category." }
        if level.isEmpty { return "Choose where the law comes from." }
        if level == "State" && state.isEmpty { return "Choose a state (or Not sure)." }
        if !bill && lawType != "Not sure" && trimmed(lawName).count < 3 {
            return "Name the law or rule you're challenging, or choose Not sure as its type."
        }
        if !(10...1000).contains(trimmed(thesis).count) { return bill ? "Say what the bill does, in a sentence." : "Add a thesis (10 to 1,000 characters)." }
        if trimmed(body).count < 20 { return bill ? "Add the bill text." : "Write the argument (at least 20 characters)." }
        if trimmed(body).count > 60000 { return "That's too long. Keep it under 60,000 characters." }
        if citations.count > 100 { return "Keep it to 100 citations." }
        return nil
    }
}

/// The columns sent to the database when posting or revising.
struct PostPayload: Encodable, Sendable {
    let draft: PostDraft
    let includeKind: Bool   // kind is set once, when posting

    enum K: String, CodingKey {
        case kind, title, category, thesis, body, citations, anonymous
        case jurisdiction_level, jurisdiction_place, law_type, law_name
        case ai_assisted, author_attests, single_subject, in_progress
        case challenges, votes_only, show_changes, ai_proofread
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: K.self)
        let t = { (s: String) in s.trimmingCharacters(in: .whitespacesAndNewlines) }
        if includeKind { try c.encode(draft.kind.rawValue, forKey: .kind) }
        try c.encode(t(draft.title), forKey: .title)
        try c.encode(draft.category, forKey: .category)
        try c.encode(draft.level, forKey: .jurisdiction_level)
        try c.encode(draft.place, forKey: .jurisdiction_place)
        try c.encode(draft.lawType, forKey: .law_type)
        try c.encode(t(draft.lawName), forKey: .law_name)
        try c.encode(t(draft.thesis), forKey: .thesis)
        try c.encode(t(draft.body), forKey: .body)
        try c.encode(draft.citations, forKey: .citations)
        try c.encode(draft.aiAssisted ?? true, forKey: .ai_assisted)
        try c.encode(draft.attests, forKey: .author_attests)
        try c.encode(draft.anonymous, forKey: .anonymous)
        try c.encode(draft.kind == .bill, forKey: .single_subject)   // LOKI only takes single-subject bills
        try c.encode(draft.inProgress, forKey: .in_progress)
        try c.encode(draft.votesOnly, forKey: .votes_only)
        try c.encode(draft.showChanges, forKey: .show_changes)
        // Sent only when true, so posting still works on a database without the column.
        if draft.aiProofread && draft.aiAssisted != true { try c.encode(true, forKey: .ai_proofread) }
        if includeKind, let challenged = draft.challenges { try c.encode(challenged, forKey: .challenges) }
    }
}

/// The draft in progress, kept only on this iPhone, encrypted (see Vault).
enum DraftStore {
    private static let key = "loki.draft.v1"

    static func load() -> PostDraft {
        Vault.load(PostDraft.self, key) ?? PostDraft()
    }

    static func save(_ draft: PostDraft) {
        Vault.save(draft, key)
    }

    static func clear() {
        Vault.remove(key)
        TheodoreChat.clearStored(chatKey(for: nil))
    }

    // Revisions of published posts also save as you type, one per post.
    private static func revisionKey(_ id: UUID) -> String { "loki.revision.\(id.uuidString)" }

    static func loadRevision(_ id: UUID) -> PostDraft? {
        Vault.load(PostDraft.self, revisionKey(id))
    }

    static func saveRevision(_ draft: PostDraft, for id: UUID) {
        Vault.save(draft, revisionKey(id))
    }

    static func clearRevision(_ id: UUID) {
        Vault.remove(revisionKey(id))
        TheodoreChat.clearStored(chatKey(for: id))
    }

    /// Where Theodore's conversation for a draft (nil) or a revision is kept.
    static func chatKey(for post: UUID?) -> String {
        post.map { "loki.theodore.\($0.uuidString)" } ?? "loki.theodore.new"
    }
}
