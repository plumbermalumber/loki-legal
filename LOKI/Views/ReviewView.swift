import SwiftUI

/// Moderators only: flagged items, judged against the guidelines and nothing else.
struct ReviewView: View {
    let onOpenPost: (UUID) -> Void
    @Environment(Library.self) private var library
    @State private var queue = ReviewQueue()
    @State private var hiding: QueueItem?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Judge conduct against the guidelines, never the opinion. Keep it up if it's just a view you disagree with.")
                .font(LokiFont.serif(16))
                .foregroundStyle(Color.lokiInk)
                .fixedSize(horizontal: false, vertical: true)
            ErrorLine(text: queue.error)
            if !queue.loaded {
                ProgressView().tint(Color.lokiMuted).frame(maxWidth: .infinity).padding(.vertical, 30)
            } else if queue.items.isEmpty {
                Card {
                    SectionLabel(text: "All clear")
                    Text("Nothing needs review right now.")
                        .font(LokiFont.serif(17))
                        .foregroundStyle(Color.lokiInk)
                }
            } else {
                ForEach(queue.items) { item in
                    QueueCard(item: item,
                              onOpen: { onOpenPost(item.postID) },
                              onKeep: { decide(item, "keep") },
                              onHide: { hiding = item },
                              onRestore: { decide(item, "restore") },
                              onRemoveVotes: { decide(item, "hide") })
                }
            }
            if !queue.feedback.isEmpty {
                Card {
                    SectionLabel(text: "Feedback · \(queue.feedback.count)")
                    ForEach(queue.feedback) { f in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(f.kind == "problem" ? "Problem" : f.kind == "feature" ? "Feature idea" : "Message")
                                .font(LokiFont.uiBold(13, relativeTo: .footnote))
                                .foregroundStyle(f.kind == "problem" ? Color.lokiWarn : Color.lokiAccent)
                            Text(f.body)
                                .font(LokiFont.serif(16))
                                .foregroundStyle(Color.lokiInk)
                                .fixedSize(horizontal: false, vertical: true)
                                .textSelection(.enabled)
                            HStack {
                                Text("\(f.fromName) · \(f.createdAt.formatted(date: .abbreviated, time: .shortened)) · v\(f.appVersion)")
                                    .font(LokiFont.ui(12, relativeTo: .caption))
                                    .foregroundStyle(Color.lokiMuted)
                                Spacer()
                                Button("Done") { Task { await queue.markHandled(f.id) } }
                                    .font(LokiFont.uiBold(13))
                            }
                        }
                        Divider().overlay(Color.lokiLine)
                    }
                }
            }
        }
        .task { await queue.load() }
        .sheet(item: $hiding) { item in
            HideSheet(item: item) { reason, note in
                try await queue.decide(item, action: "hide", reason: reason, note: note)
                await library.refresh()
            }
        }
    }

    private func decide(_ item: QueueItem, _ action: String) {
        Task {
            do {
                try await queue.decide(item, action: action)
                await library.refresh()
            } catch {
                queue.error = Friendly.message(error)
            }
        }
    }
}

private struct QueueCard: View {
    let item: QueueItem
    let onOpen: () -> Void
    let onKeep: () -> Void
    let onHide: () -> Void
    let onRestore: () -> Void
    var onRemoveVotes: () -> Void = {}

    var body: some View {
        Card {
            HStack(alignment: .firstTextBaseline) {
                Text(item.kindLabel.uppercased())
                    .font(LokiFont.uiBold(12, relativeTo: .caption))
                    .tracking(1)
                    .foregroundStyle(Color.lokiMuted)
                Spacer()
                if item.hidden {
                    Badge(label: "Hidden", symbol: "◌", tint: .lokiWarn, interactive: false)
                }
            }
            Text(item.kind == "post" ? item.title : "On “\(item.title)”")
                .font(LokiFont.serifBold(17))
                .foregroundStyle(Color.lokiInk)
                .fixedSize(horizontal: false, vertical: true)
            Text(item.excerpt)
                .font(LokiFont.serif(15, relativeTo: .subheadline))
                .foregroundStyle(Color.lokiInk.opacity(0.85))
                .lineLimit(6)
            Text("By \(item.authorName ?? "a member")\(item.anonymous ? " (anonymous to readers)" : "")")
                .font(LokiFont.ui(13, relativeTo: .footnote))
                .foregroundStyle(Color.lokiMuted)

            if item.flagCount > 0 {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(item.flagCount) flag\(item.flagCount == 1 ? "" : "s"): \(item.reasons.joined(separator: ", "))")
                        .font(LokiFont.uiBold(13, relativeTo: .footnote))
                        .foregroundStyle(Color.lokiWarn)
                    ForEach(item.notes, id: \.self) { note in
                        Text("“\(note)”")
                            .font(LokiFont.serifItalic(14, relativeTo: .footnote))
                            .foregroundStyle(Color.lokiInk)
                    }
                }
            }
            if item.revisedSinceHidden {
                Text("The author revised this after it was hidden.")
                    .font(LokiFont.uiBold(13, relativeTo: .footnote))
                    .foregroundStyle(Color.lokiOK)
            }

            if item.kind == "votes" {
                Text("Resume keeps every vote. Remove clears the past day's votes from accounts under 30 days old, then resumes the rating.")
                    .font(LokiFont.ui(12, relativeTo: .caption))
                    .foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Open the post", action: onOpen).font(LokiFont.ui(14))
                HStack(spacing: 10) {
                    Button(action: onKeep) {
                        Text("Resume rating").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.glassProminent).tint(Color.lokiOK)
                    Button(action: onRemoveVotes) {
                        Text("Remove suspicious votes").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.glass)
                }
            } else if item.kind == "chat" {
                Text("Only the reported messages are shown. Hide ends the chat; Keep up closes the report.")
                    .font(LokiFont.ui(12, relativeTo: .caption))
                    .foregroundStyle(Color.lokiMuted)
            } else {
                Button("Open the post", action: onOpen)
                    .font(LokiFont.ui(14))
            }

            if item.kind != "votes" {
            HStack(spacing: 10) {
                if item.hidden {
                    Button(action: onRestore) {
                        Text("Restore").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(Color.lokiOK)
                } else {
                    Button(action: onKeep) {
                        Text("Keep up").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(Color.lokiOK)
                }
                Button(action: onHide) {
                    Text(item.hidden ? "Keep hidden" : "Hide").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glass)
            }
            }
        }
    }
}

/// Hiding needs a reason the author will see.
private struct HideSheet: View {
    let item: QueueItem
    let hide: (String, String) async throws -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var reason: String
    @State private var note = ""
    @State private var busy = false
    @State private var error: String?

    init(item: QueueItem, hide: @escaping (String, String) async throws -> Void) {
        self.item = item
        self.hide = hide
        _reason = State(initialValue: item.reasons.first ?? FlagReason.all[0].name)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("The author is told which guideline and how to fix it. Aim for repair.")
                        .font(LokiFont.serif(16))
                        .foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Guideline").font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiInk)
                        Picker("Guideline", selection: $reason) {
                            ForEach(FlagReason.all.indices, id: \.self) { i in
                                Text(FlagReason.all[i].name).tag(FlagReason.all[i].name)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                    LokiField(label: "Note to the author", text: $note,
                              prompt: "e.g. Please argue the point, not the person.", axis: .vertical, lines: 2...5)
                    ErrorLine(text: error)
                    PrimaryButton(title: "Hide and notify", busy: busy) {
                        busy = true
                        error = nil
                        Task {
                            defer { busy = false }
                            do {
                                try await hide(reason, note)
                                dismiss()
                            } catch {
                                self.error = Friendly.message(error)
                            }
                        }
                    }
                }
                .padding(20)
            }
            .background(Color.lokiBackground.ignoresSafeArea())
            .keyboardDoneButton()
            .navigationTitle("Hide \(item.kindLabel.lowercased())")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .tint(Color.lokiAccent)
    }
}
