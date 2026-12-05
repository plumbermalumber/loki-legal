import Foundation
import Supabase

/// One citation, as CourtListener's public records saw it.
struct ZeldaResult: Decodable, Identifiable, Hashable, Sendable {
    struct Match: Decodable, Hashable, Sendable {
        let caseName: String
        let dateFiled: String
        let url: String
    }

    let input: String
    let status: String      // found, ambiguous, not_found, invalid, busy, unrecognized
    let citation: String
    let matches: [Match]

    var id: String { input }
}

struct ZeldaError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

/// Zelda: looks citations up in CourtListener through LOKI's server function.
/// Not AI. Only the citation text leaves the phone.
enum Zelda {
    private struct Request: Encodable, Sendable { let citations: [String] }
    private struct Payload: Decodable { let results: [ZeldaResult]?; let error: String? }

    static func check(_ citations: [String]) async throws -> [ZeldaResult] {
        do {
            let payload: Payload = try await supabase.functions.invoke(
                "zelda",
                options: FunctionInvokeOptions(body: Request(citations: Array(citations.prefix(50)))))
            if let error = payload.error { throw ZeldaError(message: error) }
            return payload.results ?? []
        } catch FunctionsError.httpError(let code, let data) {
            if let payload = try? JSONDecoder().decode(Payload.self, from: data), let error = payload.error {
                throw ZeldaError(message: error)
            }
            throw ZeldaError(message: code == 404
                ? "Zelda isn't set up yet."
                : "Zelda couldn't check these right now. Try again later.")
        }
    }

    /// A court opinion's text from CourtListener, so Theodore briefs the real thing.
    struct Opinion: Decodable, Sendable {
        let caseName: String
        let dateFiled: String
        let syllabus: String
        let text: String
        let truncated: Bool
        let url: String
    }

    private struct OpinionRequest: Encodable, Sendable { let opinion: String }
    private struct OpinionError: Decodable { let error: String? }

    static func opinion(_ link: String) async throws -> Opinion {
        do {
            return try await supabase.functions.invoke("zelda", options: FunctionInvokeOptions(body: OpinionRequest(opinion: link)))
        } catch FunctionsError.httpError(_, let data) {
            let message = (try? JSONDecoder().decode(OpinionError.self, from: data))?.error
            throw ZeldaError(message: message ?? "Zelda couldn't open that case right now. If this keeps happening, Zelda's server needs the latest update.")
        } catch is DecodingError {
            throw ZeldaError(message: "Zelda's server needs the latest update before she can open cases.")
        }
    }
}
