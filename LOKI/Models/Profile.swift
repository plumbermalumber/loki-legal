import Foundation

/// Public profile. Anyone can read these fields.
struct Profile: Codable, Equatable, Sendable {
    var id: UUID
    var penName: String
    var role: String
    var bio: String
    var bioAI: Bool
    var interests: [String]

    enum CodingKeys: String, CodingKey {
        case id
        case penName = "pen_name"
        case role
        case bio
        case bioAI = "bio_ai"
        case interests
    }

    static let roles = ["Attorney", "Law student", "Law professor", "Paralegal", "Researcher",
                        "Jailhouse lawyer", "Self-represented (pro se)", "Lay advocate", "Interested citizen"]

    /// Shown wherever roles appear.
    static let roleDisclaimer = "Roles are self-described. LOKI doesn't verify them, so someone may say they're a lawyer without being one. We ask everyone to be honest."
    static let interestOptions = ["Constitutional", "Criminal", "Civil Rights", "Government", "Civil & Property", "Other"]

    static let penNameRange = 2...40
    static let bioLimit = 280

    var initial: String {
        String(penName.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased()
    }
}

/// Private settings. Only the owner can read these.
struct ProfileSettings: Decodable, Equatable, Sendable {
    var aiScreening: Bool
    var deleteAt: Date?
    var notifyEdits = true
    var notifyComments = true
    var notifyMessages = true
    var notifyDaily = true

    enum CodingKeys: String, CodingKey {
        case aiScreening = "ai_screening"
        case deleteAt = "delete_at"
        case notifyEdits = "notify_edits"
        case notifyComments = "notify_comments"
        case notifyMessages = "notify_messages"
        case notifyDaily = "notify_daily"
    }

    init(aiScreening: Bool = true, deleteAt: Date? = nil) {
        self.aiScreening = aiScreening
        self.deleteAt = deleteAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        notifyEdits = c.value(.notifyEdits, true)
        notifyComments = c.value(.notifyComments, true)
        notifyMessages = c.value(.notifyMessages, true)
        notifyDaily = c.value(.notifyDaily, true)
        aiScreening = try c.decodeIfPresent(Bool.self, forKey: .aiScreening) ?? true
        // Parse the timestamp ourselves so the format the server sends never breaks decoding.
        if let raw = try? c.decodeIfPresent(String.self, forKey: .deleteAt) {
            deleteAt = Timestamp.parse(raw)
        } else {
            deleteAt = try? c.decodeIfPresent(Date.self, forKey: .deleteAt)
        }
    }
}

enum Timestamp {
    static func parse(_ s: String) -> Date? {
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = withFraction.date(from: s) { return d }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        if let d = plain.date(from: s) { return d }
        // Postgres sometimes sends "2026-12-28 04:17:00.123+00"
        let pg = DateFormatter()
        pg.locale = Locale(identifier: "en_US_POSIX")
        for f in ["yyyy-MM-dd HH:mm:ss.SSSSSSXXXXX", "yyyy-MM-dd HH:mm:ss.SSSXXXXX", "yyyy-MM-dd HH:mm:ssXXXXX", "yyyy-MM-dd HH:mm:ssX"] {
            pg.dateFormat = f
            if let d = pg.date(from: s) { return d }
        }
        return nil
    }
}
