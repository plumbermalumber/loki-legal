import SwiftUI

struct IdeaCaptureView: View {
    @State private var session = WatchSession.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    // The button sits in the middle of the first screen; recent ideas are below.
                    VStack(spacing: 10) {
                        Spacer(minLength: 0)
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

                        NavigationLink {
                            TheodoreWatchView()
                        } label: {
                            Label("Ask Theodore", systemImage: "sparkles")
                                .frame(maxWidth: .infinity)
                        }

                        Text(session.status ?? "Ideas go to My work on your iPhone.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .containerRelativeFrame(.vertical, alignment: .center)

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
                    }
                }
                .padding(.horizontal, 4)
            }
            .navigationTitle("LOKI")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
