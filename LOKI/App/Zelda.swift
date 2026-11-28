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
}
