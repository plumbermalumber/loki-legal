import Foundation
import Observation
import WatchConnectivity

/// Talks to Theodore, who runs on the paired iPhone.
@MainActor
@Observable
final class WatchSession: NSObject, WCSessionDelegate {
    static let shared = WatchSession()

    override init() {
        super.init()
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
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
