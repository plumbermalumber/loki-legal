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
    var seenByAuthor: Bool

    enum CodingKeys: String, CodingKey {
        case id, kind, body, hidden
        case seenByAuthor = "seen_by_author"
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
        seenByAuthor = c.value(.seenByAuthor, false)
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
        case "court_use": "Used in court report"
        case "chat": "Reported private chat"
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
    case post(UUID), comment(UUID), edit(UUID), courtUse(UUID)

    var id: UUID {
        switch self {
        case .post(let id), .comment(let id), .edit(let id), .courtUse(let id): id
        }
    }

    var kind: String {
        switch self {
        case .post: "post"
        case .comment: "comment"
        case .edit: "edit"
        case .courtUse: "court_use"
        }
    }

    var noun: String {
        switch self {
        case .post: "post"
        case .comment: "comment"
        case .edit: "proposed edit"
        case .courtUse: "court report"
        }
    }
}

// MARK: Used in court

struct CourtUse: Identifiable, Hashable, Sendable, Decodable {
    let id: UUID
    var postID: UUID
    var court: String
    var decided: String
    var result: String        // won, lost, partly_won
    var docketURL: String
    var createdAt: Date
    var hidden: Bool
    var reporterName: String
    var isMine: Bool
    var myFlagged: Bool

    enum CodingKeys: String, CodingKey {
        case id, court, decided, result, hidden
        case postID = "post_id", docketURL = "docket_url", createdAt = "created_at"
        case reporterName = "reporter_name", isMine = "is_mine", myFlagged = "my_flagged"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        postID = try c.decode(UUID.self, forKey: .postID)
        court = c.value(.court, "")
        decided = c.value(.decided, "")
        result = c.value(.result, "won")
        docketURL = c.value(.docketURL, "")
        createdAt = c.date(.createdAt)
        hidden = c.value(.hidden, false)
        reporterName = c.value(.reporterName, "A member")
        isMine = c.value(.isMine, false)
        myFlagged = c.value(.myFlagged, false)
    }

    var resultLabel: String {
        switch result {
        case "lost": "Lost"
        case "partly_won": "Partly won"
        default: "Won"
        }
    }
}

// MARK: Notifications and messages

struct AppNotification: Identifiable, Hashable, Sendable, Decodable {
    let id: UUID
    var kind: String
    var title: String
    var body: String
    var postID: UUID?
    var threadID: UUID?
    var createdAt: Date
    var readAt: Date?

    enum CodingKeys: String, CodingKey {
        case id, kind, title, body
        case postID = "post_id", threadID = "thread_id", createdAt = "created_at", readAt = "read_at"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        kind = c.value(.kind, "")
        title = c.value(.title, "")
        body = c.value(.body, "")
        postID = c.optional(.postID)
        threadID = c.optional(.threadID)
        createdAt = c.date(.createdAt)
        readAt = c.dateIfPresent(.readAt)
    }

    var isUnread: Bool { readAt == nil }

    /// Which filter it belongs to on the notifications screen.
    var group: String {
        switch kind {
        case "markup", "edit", "comment", "seen", "markup_used", "edit_decided": "markups"
        case "vote": "votes"
        case "tier", "court": "milestones"
        case "daily": "daily"
        case "announcement", "mod_message", "poll": "community"
        default: "other"
        }
    }

    var symbol: String {
        switch kind {
        case "edit", "edit_decided": "pencil.line"
        case "markup": "pencil.and.list.clipboard"
        case "markup_used": "checkmark.seal"
        case "vote": "hand.thumbsup.fill"
        case "tier": "rosette"
        case "daily": "sun.max.fill"
        case "comment": "bubble.left"
        case "seen": "checkmark.circle"
        case "court": "building.columns"
        case "chat": "envelope"
        case "moderation": "shield"
        case "announcement": "megaphone"
        case "mod_message": "shield.lefthalf.filled"
        case "poll": "checklist"
        default: "bell"
        }
    }
}

struct ChatThread: Identifiable, Hashable, Sendable, Decodable {
    let id: UUID
    var status: String        // requested, accepted, declined, ended
    var createdAt: Date
    var iStarted: Bool
    var otherName: String
    var aboutAnonymousPost: String?
    var lastMessage: String?
    var lastAt: Date?
    var lastIsMine: Bool
    var unread: Bool

    enum CodingKeys: String, CodingKey {
        case id, status, unread
        case createdAt = "created_at", iStarted = "i_started", otherName = "other_name"
        case aboutAnonymousPost = "about_anonymous_post", lastMessage = "last_message"
        case lastAt = "last_at", lastIsMine = "last_is_mine"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        status = c.value(.status, "requested")
        createdAt = c.date(.createdAt)
        iStarted = c.value(.iStarted, false)
        otherName = c.value(.otherName, "A member")
        aboutAnonymousPost = c.optional(.aboutAnonymousPost)
        lastMessage = c.optional(.lastMessage)
        lastAt = c.dateIfPresent(.lastAt)
        lastIsMine = c.value(.lastIsMine, false)
        unread = c.value(.unread, false)
    }

    var needsMyAnswer: Bool { status == "requested" && !iStarted }
    var isOpen: Bool { status == "accepted" }
}

struct ChatMessage: Identifiable, Hashable, Sendable, Decodable {
    let id: UUID
    var threadID: UUID
    var body: String
    var createdAt: Date
    var isMine: Bool

    enum CodingKeys: String, CodingKey {
        case id, body
        case threadID = "thread_id", createdAt = "created_at", isMine = "is_mine"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        threadID = try c.decode(UUID.self, forKey: .threadID)
        body = c.value(.body, "")
        createdAt = c.date(.createdAt)
        isMine = c.value(.isMine, false)
    }
}

struct Idea: Identifiable, Hashable, Sendable, Decodable {
    let id: UUID
    var body: String
    var source: String       // phone, watch, claude, chatgpt, gemini, connector
    var createdAt: Date
    var title: String
    var thesis: String
    var kind: String         // note, argument, bill
    var aiAssisted: Bool

    enum CodingKeys: String, CodingKey {
        case id, body, source, title, thesis, kind
        case createdAt = "created_at", aiAssisted = "ai_assisted"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        body = c.value(.body, "")
        source = c.value(.source, "phone")
        createdAt = c.date(.createdAt)
        title = c.value(.title, "")
        thesis = c.value(.thesis, "")
        kind = c.value(.kind, "note")
        aiAssisted = c.value(.aiAssisted, false)
    }

    var isDraft: Bool { kind == "argument" || kind == "bill" }

    var sourceLabel: String {
        switch source {
        case "watch": "Apple Watch"
        case "claude": "Claude"
        case "chatgpt": "ChatGPT"
        case "gemini": "Gemini"
        case "connector": "an AI app"
        default: "iPhone"
        }
    }

    var sourceSymbol: String {
        switch source {
        case "watch": "applewatch"
        case "phone": "iphone"
        default: "sparkles"
        }
    }

    /// Turns the idea into a draft for the Write screen.
    func asDraft() -> PostDraft {
        var d = PostDraft()
        d.kind = kind == "bill" ? .bill : .argument
        d.title = String(title.prefix(140))
        d.thesis = thesis
        d.body = body
        if aiAssisted {
            d.aiAssisted = true
            d.theodoreUsed = true   // came from an AI, so it stays labeled AI-assisted
        }
        return d
    }
}

struct ConnectorKey: Identifiable, Hashable, Sendable, Decodable {
    let id: UUID
    var label: String
    var createdAt: Date
    var lastUsedAt: Date?
    var useCount: Int
    var revokedAt: Date?

    enum CodingKeys: String, CodingKey {
        case id, label
        case createdAt = "created_at", lastUsedAt = "last_used_at", useCount = "use_count", revokedAt = "revoked_at"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        label = c.value(.label, "Connector")
        createdAt = c.date(.createdAt)
        lastUsedAt = c.dateIfPresent(.lastUsedAt)
        useCount = c.value(.useCount, 0)
        revokedAt = c.dateIfPresent(.revokedAt)
    }
}

struct FeedbackItem: Identifiable, Hashable, Sendable, Decodable {
    let id: UUID
    var kind: String
    var body: String
    var appVersion: String
    var createdAt: Date
    var fromName: String

    enum CodingKeys: String, CodingKey {
        case id, kind, body
        case appVersion = "app_version", createdAt = "created_at", fromName = "from_name"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        kind = c.value(.kind, "other")
        body = c.value(.body, "")
        appVersion = c.value(.appVersion, "")
        createdAt = c.date(.createdAt)
        fromName = c.value(.fromName, "A member")
    }
}

// MARK: Markups (private notes to an author)

struct Markup: Identifiable, Hashable, Sendable, Decodable {
    let id: UUID
    var postID: UUID
    var postTitle: String
    var postVersion: Int
    var reviewer: String?        // only on markups to me ("Reviewer D0FB")
    var anchorText: String?      // the sentence; nil = an overall note
    var anchorIndex: Int?
    var note: String
    var suggestion: String?
    var status: String           // open, accepted, dismissed
    var createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id, reviewer, note, suggestion, status
        case postID = "post_id", postTitle = "post_title", postVersion = "post_version"
        case anchorText = "anchor_text", anchorIndex = "anchor_index", createdAt = "created_at"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        postID = try c.decode(UUID.self, forKey: .postID)
        postTitle = c.value(.postTitle, "")
        postVersion = c.value(.postVersion, 1)
        reviewer = c.optional(.reviewer)
        anchorText = c.optional(.anchorText)
        anchorIndex = c.optional(.anchorIndex)
        note = c.value(.note, "")
        suggestion = c.optional(.suggestion)
        status = c.value(.status, "open")
        createdAt = c.date(.createdAt)
    }

    var isOverall: Bool { anchorText == nil }
    var isOpen: Bool { status == "open" }
}

/// Splits text into sentences for marking up, keeping paragraph breaks.
enum Sentences {
    struct Piece: Identifiable, Hashable { let id: Int; let text: String; let endsParagraph: Bool }

    static func split(_ text: String) -> [Piece] {
        var pieces: [Piece] = []
        let paragraphs = text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        for paragraph in paragraphs where !paragraph.isEmpty {
            var sentences: [String] = []
            paragraph.enumerateSubstrings(in: paragraph.startIndex..., options: [.bySentences, .localized]) { sub, _, _, _ in
                if let s = sub?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty { sentences.append(s) }
            }
            if sentences.isEmpty { sentences = [paragraph] }
            for (i, s) in sentences.enumerated() {
                pieces.append(Piece(id: pieces.count, text: s, endsParagraph: i == sentences.count - 1))
            }
        }
        return pieces
    }
}
