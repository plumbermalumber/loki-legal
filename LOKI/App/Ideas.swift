import Foundation
import Observation
import WatchConnectivity
import Supabase

/// Private idea notes, from the phone or the Apple Watch. Only you can see them.
@MainActor
@Observable
final class IdeaStore {
    static let shared = IdeaStore()

    var ideas: [Idea] = []
    var error: String?

    private struct NewIdea: Encodable, Sendable { let id: UUID; let body: String; let source: String; let created_at: Date }
    nonisolated private static let pendingKey = "loki.pendingIdeas"

    func load() async {
        await uploadPending()
        do {
            ideas = try await supabase.from("ideas").select("id,body,source,created_at,title,thesis,kind,ai_assisted")
                .order("created_at", ascending: false).execute().value
            error = nil
        } catch {
            self.error = Friendly.message(error)
        }
    }

    func add(_ text: String, source: String = "phone", id: UUID = UUID(), at: Date = Date()) async {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else { return }
        do {
            try await supabase.from("ideas").upsert(NewIdea(id: id, body: String(body.prefix(2000)), source: source, created_at: at),
                                                    onConflict: "id", ignoreDuplicates: true).execute()
            await load()
        } catch {
            // Offline or signed out: keep it on the phone and try again later.
            Self.keepPending(id: id, body: body, source: source, at: at)
            self.error = "Saved on this iPhone. It will sync when you're back online."
        }
    }

    func delete(_ id: UUID) async {
        _ = try? await supabase.from("ideas").delete().eq("id", value: id).execute()
        ideas.removeAll { $0.id == id }
    }

    // MARK: Ideas waiting to upload

    private struct Pending: Codable { let id: UUID; let body: String; let source: String; let at: Date }

    nonisolated static func keepPending(id: UUID, body: String, source: String, at: Date) {
        var list = (try? JSONDecoder().decode([Pending].self, from: UserDefaults.standard.data(forKey: pendingKey) ?? Data())) ?? []
        guard !list.contains(where: { $0.id == id }) else { return }
        list.append(Pending(id: id, body: body, source: source, at: at))
        UserDefaults.standard.set(try? JSONEncoder().encode(list), forKey: pendingKey)
    }

    private func uploadPending() async {
        guard let data = UserDefaults.standard.data(forKey: Self.pendingKey),
              let list = try? JSONDecoder().decode([Pending].self, from: data), !list.isEmpty else { return }
        var left: [Pending] = []
        for p in list {
            do {
                try await supabase.from("ideas").upsert(NewIdea(id: p.id, body: p.body, source: p.source, created_at: p.at),
                                                        onConflict: "id", ignoreDuplicates: true).execute()
            } catch {
                left.append(p)
            }
        }
        UserDefaults.standard.set(try? JSONEncoder().encode(left), forKey: Self.pendingKey)
    }
}

/// Receives ideas spoken on the Apple Watch.
final class PhoneSession: NSObject, WCSessionDelegate {
    static let shared = PhoneSession()

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        guard let text = userInfo["idea"] as? String else { return }
        let id = (userInfo["id"] as? String).flatMap(UUID.init(uuidString:)) ?? UUID()
        let at = (userInfo["at"] as? Double).map(Date.init(timeIntervalSince1970:)) ?? Date()
        // Keep it first, so it's never lost even if the app is closed before uploading.
        IdeaStore.keepPending(id: id, body: text, source: "watch", at: at)
        Task { @MainActor in await IdeaStore.shared.load() }
    }

    /// "Ask Theodore" from the watch: answer on this iPhone and send the reply back.
    func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
        guard let question = message["ask"] as? String else { replyHandler([:]); return }
        let history = message["history"] as? String ?? ""
        Task { @MainActor in
            do {
                let answer = try await Theodore.watchAnswer(question, history: history)
                replyHandler(["answer": answer])
            } catch {
                replyHandler(["error": Theodore.isReady ? Theodore.friendly(error) : Theodore.availability.message])
            }
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { WCSession.default.activate() }
}
