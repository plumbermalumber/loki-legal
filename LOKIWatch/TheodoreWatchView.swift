import SwiftUI

/// Talk an idea through with Theodore. Nothing is saved.
struct TheodoreWatchView: View {
    @State private var session = WatchSession.shared
    @State private var turns: [(question: String, answer: String)] = []
    @State private var busy = false
    @State private var error: String?

    private var transcript: String {
        turns.map { "You: \($0.question)\nTheodore: \($0.answer)" }.joined(separator: "\n\n")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if turns.isEmpty && !busy {
                    Text("Ask Theodore to sharpen an idea, find the strongest objection, or suggest a thesis.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                ForEach(Array(turns.enumerated()), id: \.offset) { _, turn in
                    Text(turn.question)
                        .font(.footnote.weight(.semibold))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .multilineTextAlignment(.trailing)
                    Text(turn.answer)
                        .font(.footnote)
                        .padding(8)
                        .background(Color.accentColor.opacity(0.18), in: RoundedRectangle(cornerRadius: 10))
                }
                if busy {
                    HStack { ProgressView(); Text("Thinking…").font(.footnote) }
                }
                if let error {
                    Text(error).font(.footnote).foregroundStyle(.orange)
                }

                TextFieldLink(prompt: Text("Ask Theodore")) {
                    Label(turns.isEmpty ? "Ask" : "Ask more", systemImage: "mic.fill")
                        .frame(maxWidth: .infinity)
                } onSubmit: { question in
                    ask(question)
                }
                .buttonStyle(.borderedProminent)
                .disabled(busy)

                Text("✦ AI-written answers, from your iPhone. May be wrong. Nothing is saved.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Ask Theodore")
    }

    private func ask(_ question: String) {
        let q = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do {
                let answer = try await session.ask(q, history: transcript)
                turns.append((q, answer))
            } catch let e as WatchSession.TheodoreError {
                error = e.message
            } catch {
                self.error = "Couldn't reach Theodore."
            }
        }
    }
}
