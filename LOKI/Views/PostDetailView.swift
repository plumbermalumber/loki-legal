import SwiftUI

/// The full argument or bill: text first, then voting, then the author's tools.
struct PostDetailView: View {
    let id: UUID
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss

    @State private var revising = false
    @State private var confirmDelete = false
    @State private var error: String?

    var body: some View {
        Group {
            if let post = library.post(id) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        header(post)
                        thesis(post)
                        bodyText(post)
                        if !post.citations.isEmpty { citations(post) }
                        VoteBar(post: post)
                        Text("“Sound” means readers found it persuasive. It isn't legal advice, and it may not fit your facts.")
                            .font(LokiFont.ui(12, relativeTo: .caption))
                            .foregroundStyle(Color.lokiMuted)
                            .fixedSize(horizontal: false, vertical: true)
                        if post.isMine { authorTools(post) }
                    }
                    .padding(20)
                }
                .refreshable { await library.refresh() }
                .sheet(isPresented: $revising) {
                    NavigationStack {
                        ScrollView {
                            WriteView(editing: post) { _ in revising = false }
                                .padding(20)
                        }
                        .background(Color.lokiBackground.ignoresSafeArea())
                        .scrollDismissesKeyboard(.interactively)
                        .keyboardDoneButton()
                        .navigationTitle(post.kind == .bill ? "Revise bill" : "Revise argument")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { revising = false } }
                        }
                    }
                    .tint(Color.lokiAccent)
                    .environment(library)
                }
            } else {
                ContentUnavailableView("This post isn't available", systemImage: "doc.questionmark",
                                       description: Text("It may have been deleted."))
            }
        }
        .background(Color.lokiBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Sections

    private func header(_ post: Post) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text((post.kind == .bill ? "Proposed legislation · " : "") + post.category)
                .font(LokiFont.uiBold(12, relativeTo: .caption))
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(Color.lokiMuted)
            Text(post.title)
                .font(LokiFont.serifBold(26, relativeTo: .title))
                .foregroundStyle(Color.lokiInk)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            BadgeRow(post: post)
            VStack(alignment: .leading, spacing: 3) {
                Text(bylineText(post))
                if !post.whereLine.isEmpty { Text(post.whereLine) }
                if !post.lawName.isEmpty {
                    Text((post.kind == .bill ? "Amends or repeals: " : "Challenges: ") + post.lawName)
                }
            }
            .font(LokiFont.ui(13, relativeTo: .footnote))
            .foregroundStyle(Color.lokiMuted)
            .textSelection(.enabled)
        }
    }

    private func bylineText(_ post: Post) -> String {
        var parts = [post.byline]
        if let role = post.authorRole, !post.anonymous { parts.append(role) }
        parts.append(post.createdAt.formatted(date: .abbreviated, time: .omitted))
        if post.version > 1 {
            parts.append("version \(post.version), revised \(post.updatedAt.formatted(date: .abbreviated, time: .omitted))")
        }
        return parts.joined(separator: " · ")
    }

    private func thesis(_ post: Post) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel(text: post.kind == .bill ? "The one subject" : "Thesis")
            Text(post.thesis)
                .font(LokiFont.serifItalic(18, relativeTo: .body))
                .foregroundStyle(Color.lokiInk)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .padding(.leading, 14)
        .overlay(alignment: .leading) {
            Rectangle().fill(Color.lokiBrass).frame(width: 3)
        }
    }

    private func bodyText(_ post: Post) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: post.kind == .bill ? "Bill text" : "Argument")
            Text(post.body)
                .font(LokiFont.serif(17))
                .foregroundStyle(Color.lokiInk)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
    }

    private func citations(_ post: Post) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "Citations · \(post.citations.count)")
            ForEach(Array(post.citations.enumerated()), id: \.offset) { _, cite in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("§").foregroundStyle(Color.lokiBrass).accessibilityHidden(true)
                    Text(cite)
                        .font(LokiFont.serif(15, relativeTo: .subheadline))
                        .foregroundStyle(Color.lokiInk)
                        .textSelection(.enabled)
                }
            }
            Text("Zelda will check citations against public court records in a later update. Until then, verify them yourself.")
                .font(LokiFont.ui(12, relativeTo: .caption))
                .foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func authorTools(_ post: Post) -> some View {
        Card {
            SectionLabel(text: "Your \(post.kind.label.lowercased())")
            HStack(spacing: 10) {
                Button { revising = true } label: {
                    Label("Revise", systemImage: "pencil").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glass)
                Button(role: .destructive) { confirmDelete = true } label: {
                    Label("Delete", systemImage: "trash").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glass)
            }
            ErrorLine(text: error)
        }
        .confirmationDialog("Delete this \(post.kind.label.lowercased())?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                Task {
                    do {
                        try await library.delete(post.id)
                        dismiss()
                    } catch {
                        self.error = Friendly.message(error)
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("It's removed for everyone, with its votes. This can't be undone.")
        }
    }
}

/// Sound / Not sound. Tap your choice again to take your vote back.
struct VoteBar: View {
    let post: Post
    @Environment(Library.self) private var library

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "Is it sound?")
            if post.isMine {
                Text("You can't vote on your own \(post.kind.label.lowercased()).")
                    .font(LokiFont.ui(14))
                    .foregroundStyle(Color.lokiMuted)
            } else {
                HStack(spacing: 10) {
                    voteButton(sound: true, title: "Sound", symbol: "checkmark")
                    voteButton(sound: false, title: "Not sound", symbol: "xmark")
                }
            }
            Text(tally)
                .font(LokiFont.ui(13, relativeTo: .footnote))
                .foregroundStyle(Color.lokiMuted)
                .contentTransition(.numericText())
                .animation(.smooth, value: post.soundCount + post.unsoundCount * 1000)
            if let error = library.error, !post.isMine {
                ErrorLine(text: error)
            }
        }
        .sensoryFeedback(.selection, trigger: post.myVote)
    }

    private var tally: String {
        if post.totalVotes == 0 { return "No votes yet." }
        let pct = Int((Double(post.soundCount) / Double(post.totalVotes) * 100).rounded())
        return "\(post.soundCount) sound · \(post.unsoundCount) not sound · \(pct)% sound"
    }

    @ViewBuilder
    private func voteButton(sound: Bool, title: String, symbol: String) -> some View {
        let chosen = post.myVote == sound
        let button = Button {
            Task { await library.vote(post.id, sound: chosen ? nil : sound) }
        } label: {
            Label(title, systemImage: symbol)
                .font(LokiFont.uiBold(16, relativeTo: .body))
                .frame(maxWidth: .infinity, minHeight: 34)
        }
        .accessibilityValue(chosen ? "Your vote. Tap to take it back." : "")
        if chosen {
            button.buttonStyle(.glassProminent).tint(sound ? Color.lokiOK : Color.lokiWarn)
        } else {
            button.buttonStyle(.glass)
        }
    }
}
