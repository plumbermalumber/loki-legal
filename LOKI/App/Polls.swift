import Foundation
import Observation
import Supabase

/// A question moderators ask the community, like which feature to build next.
struct Poll: Identifiable, Decodable, Sendable {
    let id: UUID
    let question: String
    let options: [String]
    let closesAt: Date
    /// Totals, shown once you've voted (or the poll has closed).
    let counts: [Int]?
    let total: Int
    var myChoice: Int?

    var isOpen: Bool { closesAt > Date() }

    enum CodingKeys: String, CodingKey {
        case id, question, options, counts, total
        case closesAt = "closes_at", myChoice = "my_choice"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        question = c.value(.question, "")
        options = c.value(.options, [String]())
        closesAt = c.date(.closesAt)
        counts = c.optional(.counts)
        total = c.value(.total, 0)
        myChoice = c.optional(.myChoice)
    }
}

/// Feature polls for everyone, and messages moderators send.
@MainActor
@Observable
final class Community {
    var polls: [Poll] = []

    func loadPolls() async {
        if let list: [Poll] = try? await supabase.rpc("recent_polls").execute().value { polls = list }
    }

    private struct VoteParam: Encodable, Sendable { let p_poll: UUID; let p_choice: Int }

    func vote(_ poll: Poll, choice: Int) async throws {
        try await supabase.rpc("vote_poll", params: VoteParam(p_poll: poll.id, p_choice: choice)).execute()
        await loadPolls()
    }

    // MARK: Moderators only (the server checks)

    private struct AnnounceParam: Encodable, Sendable { let p_title: String; let p_body: String }
    private struct MessageParam: Encodable, Sendable { let p_pen: String; let p_title: String; let p_body: String }
    private struct PollParam: Encodable, Sendable { let p_question: String; let p_options: [String]; let p_days: Int }

    /// Returns how many members it reached.
    func announce(title: String, body: String) async throws -> Int {
        let n: Int = try await supabase.rpc("mod_announce", params: AnnounceParam(p_title: title, p_body: body)).execute().value
        await Self.sendPushes(for: n)
        return n
    }

    func message(penName: String, title: String, body: String) async throws {
        try await supabase.rpc("mod_message", params: MessageParam(p_pen: penName, p_title: title, p_body: body)).execute()
        Push.flush()
    }

    func createPoll(question: String, options: [String], days: Int) async throws {
        _ = try await supabase.rpc("create_poll", params: PollParam(p_question: question, p_options: options, p_days: days)).execute()
        await Self.sendPushes(for: 1000)
        await loadPolls()
    }

    /// The push sender handles 50 at a time, so a message to everyone takes a few rounds.
    private static func sendPushes(for count: Int) async {
        for _ in 0..<min(20, max(1, (count + 49) / 50)) {
            _ = try? await supabase.functions.invoke("push")
        }
    }
}
