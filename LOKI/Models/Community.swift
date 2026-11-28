import Foundation

// MARK: Decoding helpers

extension KeyedDecodingContainer {
    /// A value, or a fallback when it's missing or null.
    func value<T: Decodable>(_ key: Key, _ fallback: T) -> T {
        ((try? decodeIfPresent(T.self, forKey: key)) ?? nil) ?? fallback
    }

    func optional<T: Decodable>(_ key: Key) -> T? {
        (try? decodeIfPresent(T.self, forKey: key)) ?? nil
    }

    /// Timestamps from Postgres, in whichever format they arrive.
    func dateIfPresent(_ key: Key) -> Date? {
        if let s: String = optional(key), let d = Timestamp.parse(s) { return d }
        return optional(key)
    }

    func date(_ key: Key) -> Date { dateIfPresent(key) ?? Date() }
}

// MARK: Comments (discussion, counterarguments, edit talk)

struct Comment: Identifiable, Hashable, Sendable, Decodable {
    let id: UUID
    var postID: UUID
    var editID: UUID?
    var kind: String          // "comment" or "counter"
    var body: String
    var aiAssisted: Bool
    var createdAt: Date
    var hidden: Bool
    var modNote: String
    var byPostAuthor: Bool
    var authorName: String?
    var authorRole: String?
    var isMine: Bool
    var myFlagged: Bool

    enum CodingKeys: String, CodingKey {
        case id, kind, body, hidden
        case postID = "post_id", editID = "edit_id", aiAssisted = "ai_assisted", createdAt = "created_at"
        case modNote = "mod_note", byPostAuthor = "by_post_author", authorName = "author_name"
        case authorRole = "author_role", isMine = "is_mine", myFlagged = "my_flagged"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        postID = try c.decode(UUID.self, forKey: .postID)
        editID = c.optional(.editID)
        kind = c.value(.kind, "comment")
        body = c.value(.body, "")
        aiAssisted = c.value(.aiAssisted, false)
        createdAt = c.date(.createdAt)
        hidden = c.value(.hidden, false)
        modNote = c.value(.modNote, "")
        byPostAuthor = c.value(.byPostAuthor, false)
        authorName = c.optional(.authorName)
        authorRole = c.optional(.authorRole)
        isMine = c.value(.isMine, false)
        myFlagged = c.value(.myFlagged, false)
    }

    var isCounter: Bool { kind == "counter" }

    var displayName: String {
        if isMine { return byPostAuthor ? "You (author)" : "You" }
        if let authorName { return authorName }
        return byPostAuthor ? "The author" : "A member"
    }
}

// MARK: Proposed edits

struct ProposedEdit: Identifiable, Hashable, Sendable, Decodable {
    let id: UUID
    var postID: UUID
    var baseVersion: Int
    var body: String
    var note: String
    var aiAssisted: Bool
    var status: String        // open, accepted, declined, withdrawn
    var createdAt: Date
    var decidedAt: Date?
    var hidden: Bool
    var modNote: String
    var authorName: String?
    var authorRole: String?
    var isMine: Bool
    var onMyPost: Bool
    var postTitle: String
    var postVersion: Int
    var postBody: String
    var talkCount: Int
    var myFlagged: Bool

    enum CodingKeys: String, CodingKey {
        case id, body, note, status, hidden
        case postID = "post_id", baseVersion = "base_version", aiAssisted = "ai_assisted"
        case createdAt = "created_at", decidedAt = "decided_at", modNote = "mod_note"
        case authorName = "author_name", authorRole = "author_role", isMine = "is_mine"
        case onMyPost = "on_my_post", postTitle = "post_title", postVersion = "post_version"
        case postBody = "post_body", talkCount = "talk_count", myFlagged = "my_flagged"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        postID = try c.decode(UUID.self, forKey: .postID)
        baseVersion = c.value(.baseVersion, 1)
        body = c.value(.body, "")
        note = c.value(.note, "")
        aiAssisted = c.value(.aiAssisted, false)
        status = c.value(.status, "open")
        createdAt = c.date(.createdAt)
        decidedAt = c.dateIfPresent(.decidedAt)
        hidden = c.value(.hidden, false)
        modNote = c.value(.modNote, "")
        authorName = c.optional(.authorName)
        authorRole = c.optional(.authorRole)
        isMine = c.value(.isMine, false)
        onMyPost = c.value(.onMyPost, false)
        postTitle = c.value(.postTitle, "")
        postVersion = c.value(.postVersion, 1)
        postBody = c.value(.postBody, "")
        talkCount = c.value(.talkCount, 0)
        myFlagged = c.value(.myFlagged, false)
    }

    var isOpen: Bool { status == "open" }
    var isStale: Bool { isOpen && baseVersion != postVersion }
    var displayName: String { isMine ? "You" : (authorName ?? "A member") }

    var statusLabel: String {
        switch status {
        case "accepted": "Accepted"
        case "declined": "Declined"
        case "withdrawn": "Withdrawn"
        default: "Open"
        }
    }
}

// MARK: Version history

struct HistoryEntry: Identifiable, Hashable, Sendable, Decodable {
    var postID: UUID
    var version: Int
    var title: String
    var thesis: String
    var body: String
    var replacedAt: Date
    var editID: UUID?
    var replacedByEditAuthor: String?

    var id: Int { version }

    enum CodingKeys: String, CodingKey {
        case version, title, thesis, body
        case postID = "post_id", replacedAt = "replaced_at", editID = "edit_id"
        case replacedByEditAuthor = "replaced_by_edit_author"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        postID = try c.decode(UUID.self, forKey: .postID)
        version = c.value(.version, 1)
        title = c.value(.title, "")
        thesis = c.value(.thesis, "")
        body = c.value(.body, "")
        replacedAt = c.date(.replacedAt)
        editID = c.optional(.editID)
        replacedByEditAuthor = c.optional(.replacedByEditAuthor)
    }

    var replacedBy: String {
        if editID != nil { return "an edit by \(replacedByEditAuthor ?? "a member")" }
        return "the author"
    }
}

// MARK: Moderation

struct QueueItem: Identifiable, Hashable, Sendable, Decodable {
    var kind: String          // post, comment, edit
    let id: UUID
    var postID: UUID
    var title: String
    var excerpt: String
    var authorName: String?
    var anonymous: Bool
    var hidden: Bool
    var modNote: String
    var flagCount: Int
    var reasons: [String]
    var notes: [String]
    var revisedSinceHidden: Bool
    var latest: Date

    enum CodingKeys: String, CodingKey {
        case kind, id, title, excerpt, anonymous, hidden, reasons, notes, latest
        case postID = "post_id", authorName = "author_name", modNote = "mod_note"
        case flagCount = "flag_count", revisedSinceHidden = "revised_since_hidden"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = c.value(.kind, "post")
        id = try c.decode(UUID.self, forKey: .id)
        postID = try c.decode(UUID.self, forKey: .postID)
        title = c.value(.title, "")
        excerpt = c.value(.excerpt, "")
        authorName = c.optional(.authorName)
        anonymous = c.value(.anonymous, false)
        hidden = c.value(.hidden, false)
        modNote = c.value(.modNote, "")
        flagCount = c.value(.flagCount, 0)
        reasons = c.value(.reasons, [])
        notes = c.value(.notes, [])
        revisedSinceHidden = c.value(.revisedSinceHidden, false)
        latest = c.date(.latest)
    }

    var kindLabel: String {
        switch kind {
        case "comment": "Comment"
        case "edit": "Proposed edit"
        default: "Post"
        }
    }
}

struct BlockEntry: Identifiable, Hashable, Sendable, Decodable {
    let id: UUID
    var label: String
    var createdAt: Date

    enum CodingKeys: String, CodingKey { case id, label, createdAt = "created_at" }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        label = c.value(.label, "A member")
        createdAt = c.date(.createdAt)
    }
}

/// What can be flagged: the guidelines' "Not allowed" list (minus bad-faith flagging itself).
enum FlagReason {
    static let all: [(name: String, detail: String)] = [
        ("Harassment", "Attacking, insulting or repeatedly targeting a person instead of their argument."),
        ("Threats", "Threatening or encouraging violence against anyone."),
        ("Personal information", "Someone's private details, such as a home address, phone number or medical information."),
        ("Confidential client information", "Anything covered by attorney-client privilege or a duty of confidentiality."),
        ("Impersonation", "Pretending to be someone else, or claiming to be a lawyer when they aren't."),
        ("Helping someone commit a crime", "Instructions for breaking a law, rather than arguing it should change."),
        ("Spam", "Advertising, self-promotion, or posts that aren't legal arguments.")
    ]
}

/// Something that can be flagged or whose author can be blocked.
enum Target: Hashable, Identifiable, Sendable {
    case post(UUID), comment(UUID), edit(UUID)

    var id: UUID {
        switch self {
        case .post(let id), .comment(let id), .edit(let id): id
        }
    }

    var kind: String {
        switch self {
        case .post: "post"
        case .comment: "comment"
        case .edit: "edit"
        }
    }

    var noun: String {
        switch self {
        case .post: "post"
        case .comment: "comment"
        case .edit: "proposed edit"
        }
    }
}
