import Foundation
import Observation
import WatchConnectivity

/// Sends ideas to the iPhone. Uses Apple's queued delivery, so an idea arrives even if
/// the phone is out of reach or LOKI isn't open; it's delivered as soon as it can be.
@MainActor
@Observable
final class WatchSession: NSObject, WCSessionDelegate {
    static let shared = WatchSession()

    struct SentIdea: Codable, Identifiable {
        let id: UUID
        let text: String
        let at: Date
    }

    var recent: [SentIdea] = []
    var status: String?
    private let key = "loki.watch.recent"

    override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey: key),
           let list = try? JSONDecoder().decode([SentIdea].self, from: data) {
            recent = list
        }
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    func send(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let idea = SentIdea(id: UUID(), text: trimmed, at: Date())
        WCSession.default.transferUserInfo([
            "idea": idea.text,
            "id": idea.id.uuidString,
            "at": idea.at.timeIntervalSince1970
        ])
        recent.insert(idea, at: 0)
        recent = Array(recent.prefix(10))
        UserDefaults.standard.set(try? JSONEncoder().encode(recent), forKey: key)
        status = "Saved. It'll appear in My work on your iPhone."
    }

    struct TheodoreError: Error { let message: String }

    /// Asks Theodore, who runs on the paired iPhone.
    func ask(_ question: String, history: String) async throws -> String {
        guard WCSession.default.isReachable else {
            throw TheodoreError(message: "Theodore lives on your iPhone. Bring it closer, or open LOKI on it.")
        }
        return try await withCheckedThrowingContinuation { continuation in
            WCSession.default.sendMessage(["ask": question, "history": history], replyHandler: { reply in
                if let answer = reply["answer"] as? String {
                    continuation.resume(returning: answer)
                } else {
                    continuation.resume(throwing: TheodoreError(message: reply["error"] as? String ?? "Theodore couldn't answer that."))
                }
            }, errorHandler: { _ in
                continuation.resume(throwing: TheodoreError(message: "Couldn't reach your iPhone. Try again."))
            })
        }
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
}
