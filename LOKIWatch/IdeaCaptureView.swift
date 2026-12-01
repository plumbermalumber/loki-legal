import SwiftUI

struct IdeaCaptureView: View {
    @State private var session = WatchSession.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    // Opens the system input; tap the microphone to dictate. Only the text is kept.
                    TextFieldLink(prompt: Text("Speak your idea")) {
                        VStack(spacing: 6) {
                            Image(systemName: "mic.fill")
                                .font(.system(size: 34, weight: .semibold))
                            Text("New idea")
                                .font(.headline)
                        }
                        .frame(maxWidth: .infinity, minHeight: 104)
                    } onSubmit: { text in
                        session.send(text)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.accentColor)
                    .accessibilityLabel("New idea")
                    .accessibilityHint("Dictate an idea for an argument")

                    if let status = session.status {
                        Text(status)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    if !session.recent.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("RECENT")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                            ForEach(session.recent) { idea in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(idea.text).font(.footnote).lineLimit(3)
                                    Text(idea.at.formatted(date: .omitted, time: .shortened))
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .padding(.top, 6)
                    }
                }
                .padding(.horizontal, 4)
            }
            .navigationTitle("LOKI")
        }
    }
}
