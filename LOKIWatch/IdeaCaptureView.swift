import SwiftUI

struct IdeaCaptureView: View {
    @State private var session = WatchSession.shared

    private let brass = Color(red: 0.80, green: 0.68, blue: 0.39)
    private let federal = Color(red: 0.17, green: 0.29, blue: 0.43)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    Text("LOKI")
                        .font(.system(.footnote, design: .serif).weight(.semibold))
                        .tracking(4)
                        .foregroundStyle(brass)
                        .accessibilityAddTraits(.isHeader)

                    GlassEffectContainer(spacing: 10) {
                        VStack(spacing: 10) {
                            // Opens the system input; tap the microphone to dictate. Only the text is kept.
                            TextFieldLink(prompt: Text("Speak your idea")) {
                                VStack(spacing: 4) {
                                    Image(systemName: "mic.fill")
                                        .font(.system(size: 24, weight: .semibold))
                                    Text("New idea")
                                        .font(.headline)
                                }
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 80)
                                .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                            }
                            onSubmit: { text in
                                session.send(text)
                            }
                            .buttonStyle(.plain)
                            .glassEffect(.regular.tint(brass.opacity(0.55)).interactive(),
                                         in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                            .accessibilityLabel("New idea")
                            .accessibilityHint("Dictate an idea for an argument")

                            NavigationLink {
                                TheodoreWatchView()
                            } label: {
                                Label("Ask Theodore", systemImage: "sparkles")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 46)
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .glassEffect(.regular.interactive(), in: Capsule())
                        }
                    }

                    Text(session.status ?? "Ideas go to My work on your iPhone.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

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
                        .padding(.top, 8)
                    }
                }
                .padding(.horizontal, 6)
            }
            // A soft Federal-blue glow behind the glass, so it has something to catch.
            .containerBackground(
                LinearGradient(colors: [federal.opacity(0.9), federal.opacity(0.35), .black],
                               startPoint: .top, endPoint: .bottom),
                for: .navigation)
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}
