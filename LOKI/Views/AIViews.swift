import SwiftUI

// MARK: Theodore, writing with you

/// Theodore's panel at the top of Write, in AI-assisted mode.
struct TheodorePanel: View {
    @Binding var draft: PostDraft
    @State private var chat = TheodoreChat()
    @State private var input = ""
    @State private var undo: Snapshot?
    @State private var chatting = false

    private struct Snapshot: Equatable { let title: String; let thesis: String; let body: String }

    private enum Field { case title, thesis, body }

    private struct Chip: Identifiable {
        let label: String
        let request: String
        let writes: Set<Field>?   // nil = answer in the chat
        var id: String { label }
    }

    private var chips: [Chip] {
        if draft.kind == .bill {
            return [
                Chip(label: "Draft the bill", request: "Draft the bill from what I've filled in.", writes: [.title, .thesis, .body]),
                Chip(label: "Format as a bill", request: "Rewrite my text in proper bill form without changing what it does.", writes: [.body]),
                Chip(label: "Is it one subject?", request: "Does this bill truly address a single subject? If not, what should be cut?", writes: nil),
                Chip(label: "Help me narrow it", request: "Narrow this bill to its single most important subject.", writes: [.thesis, .body]),
                Chip(label: "Run scenarios", request: "Walk through three realistic scenarios showing how this bill would work, including one where it could go wrong.", writes: nil),
                Chip(label: "Constitutional problems?", request: "What constitutional problems could this bill face?", writes: nil)
            ]
        }
        return [
            Chip(label: "Write a first draft", request: "Write a first draft from what I've filled in.", writes: [.title, .thesis, .body]),
            Chip(label: "Stress-test it", request: "Stress-test this argument. Where is it weakest?", writes: nil),
            Chip(label: "Strongest counterargument?", request: "What is the strongest counterargument, and how would I answer it?", writes: nil),
            Chip(label: "Tighten the thesis", request: "Tighten the thesis into one sharp sentence.", writes: [.thesis]),
            Chip(label: "Make it shorter", request: "Make the text shorter and clearer without losing any point.", writes: [.body])
        ]
    }

    var body: some View {
        Card {
            HStack(alignment: .firstTextBaseline) {
                Text("Theodore")
                    .font(LokiFont.serifBold(19, relativeTo: .headline))
                    .foregroundStyle(Color.lokiInk)
                Text("✦ AI on your iPhone · may be wrong")
                    .font(LokiFont.ui(12, relativeTo: .caption))
                    .foregroundStyle(Color.lokiBrass)
                Spacer()
                if !chat.messages.isEmpty {
                    Button("Clear") { chat.reset() }
                        .font(LokiFont.ui(13))
                }
            }

            if !Theodore.isReady {
                Text(Theodore.availability.message)
                    .font(LokiFont.ui(14))
                    .foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                if chat.messages.isEmpty {
                    Text(draft.kind == .bill
                         ? "Tell Theodore what the bill should do. He drafts it in bill form below, runs scenarios with you, and helps keep it to one subject."
                         : "Tell Theodore what you want to argue. He writes it into the draft below and revises as you talk.")
                        .font(LokiFont.serif(15))
                        .foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // The latest reply here; the whole conversation opens full screen.
                if let last = chat.messages.last(where: \.fromTheodore) { bubble(last) }
                if chat.busy {
                    HStack(spacing: 8) {
                        ProgressView().tint(Color.lokiBrass)
                        Text("Theodore is writing…").font(LokiFont.ui(13)).foregroundStyle(Color.lokiMuted)
                    }
                }
                ErrorLine(text: chat.error)

                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(chips) { chip in
                            Button(chip.label) { run(chip.request, writes: chip.writes) }
                                .font(LokiFont.ui(13))
                                .buttonStyle(.glass)
                                .disabled(chat.busy)
                        }
                    }
                }
                .scrollIndicators(.hidden)

                Button { chatting = true } label: {
                    Label(chat.messages.isEmpty ? "Talk with Theodore" : "Continue the conversation", systemImage: "bubble.left.and.text.bubble.right")
                        .font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glassProminent)
                .tint(Color.lokiAccent)

                if let undo {
                    Button {
                        draft.title = undo.title
                        draft.thesis = undo.thesis
                        draft.body = undo.body
                        self.undo = nil
                    } label: {
                        Label("Undo Theodore's changes", systemImage: "arrow.uturn.backward")
                            .font(LokiFont.ui(14))
                    }
                }
                Text("Theodore never invents citations; he marks [citation needed] instead. Nothing posts until you publish, and using him labels your post AI-assisted.")
                    .font(LokiFont.ui(12, relativeTo: .caption))
                    .foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .sheet(isPresented: $chatting) {
            TheodoreChatScreen(chat: chat, input: $input, chips: chips.map { ($0.label, $0.request, $0.writes != nil) },
                               kind: draft.kind,
                               onAsk: { run($0, writes: nil) },
                               onWrite: { run($0, writes: [.title, .thesis, .body]) },
                               onChip: { label in
                                   if let c = chips.first(where: { $0.label == label }) { run(c.request, writes: c.writes) }
                               })
        }
    }

    private func bubble(_ m: TheodoreChat.Message) -> some View {
        HStack(alignment: .top, spacing: 8) {
            if m.fromTheodore {
                Text("T")
                    .font(LokiFont.display(15, relativeTo: .body))
                    .foregroundStyle(Color.lokiInk)
                    .frame(width: 26, height: 26)
                    .background(Circle().stroke(Color.lokiBrass, lineWidth: 1.2))
                    .accessibilityHidden(true)
            } else {
                Spacer(minLength: 40)
            }
            Text(m.text)
                .font(LokiFont.serif(15))
                .foregroundStyle(Color.lokiInk)
                .padding(10)
                .background(m.fromTheodore ? Color.lokiBrass.opacity(0.10) : Color.lokiAccent.opacity(0.10),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .accessibilityLabel(m.fromTheodore ? "Theodore: \(m.text)" : "You: \(m.text)")
            if m.fromTheodore { Spacer(minLength: 20) }
        }
    }

    private func send(writes: Set<Field>?) {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        input = ""
        run(text, writes: writes)
    }

    private func run(_ request: String, writes: Set<Field>?) {
        hideKeyboard()
        draft.aiAssisted = true
        draft.theodoreUsed = true
        Task {
            guard let writes else {
                await chat.ask(request, about: draft)
                return
            }
            guard let result = await chat.write(request, from: draft) else { return }
            undo = Snapshot(title: draft.title, thesis: draft.thesis, body: draft.body)
            if writes.contains(.title) { draft.title = String(result.title.prefix(140)) }
            if writes.contains(.thesis) { draft.thesis = result.thesis }
            if writes.contains(.body) { draft.body = result.body }
        }
    }
}

// MARK: Explain it simply

struct ExplainSimply: View {
    let post: Post
    @State private var text: String?
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        if Theodore.isReady {
            VStack(alignment: .leading, spacing: 10) {
                if let text {
                    HStack {
                        SectionLabel(text: "In plain English")
                        Badge(label: "AI-written", symbol: "✦", tint: .lokiBrass)
                    }
                    Text(text)
                        .font(LokiFont.serif(17))
                        .foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Written by Theodore on your iPhone. It may miss nuance, and it isn't saved.")
                        .font(LokiFont.ui(12, relativeTo: .caption))
                        .foregroundStyle(Color.lokiMuted)
                } else {
                    Button {
                        explain()
                    } label: {
                        HStack(spacing: 8) {
                            if busy { ProgressView().tint(Color.lokiBrass) }
                            Text(busy ? "Theodore is reading…" : "✦ Explain it simply")
                                .font(LokiFont.uiBold(15))
                        }
                        .frame(maxWidth: .infinity, minHeight: 32)
                    }
                    .buttonStyle(.glass)
                    .disabled(busy)
                }
                ErrorLine(text: error)
            }
            .padding(14)
            .background(Color.lokiBrass.opacity(text == nil ? 0 : 0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private func explain() {
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do {
                text = try await Theodore.explainSimply(title: post.title, thesis: post.thesis, body: post.body)
            } catch {
                self.error = Theodore.friendly(error)
            }
        }
    }
}

// MARK: Zelda, checking citations

struct ZeldaPanel: View {
    let citations: [String]
    @AppStorage(PrivateMode.key) private var privateMode = false
    @State private var results: [ZeldaResult] = []
    @State private var checked: [String] = []
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("Zelda").font(LokiFont.serifBold(16)).foregroundStyle(Color.lokiInk)
                Text("looks up public court records").font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
            }
            if privateMode {
                Text("Off in Private mode, because checking sends the citation text to CourtListener. Turn Private mode off in your profile to use Zelda.")
                    .font(LokiFont.ui(13, relativeTo: .footnote))
                    .foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
            if !results.isEmpty && checked == citations {
                ForEach(results) { r in row(r) }
            }
            ErrorLine(text: error)
            Button {
                check()
            } label: {
                HStack(spacing: 8) {
                    if busy { ProgressView().tint(Color.lokiMuted) }
                    Text(busy ? "Checking…" : (results.isEmpty || checked != citations ? "Check these citations" : "Check again"))
                        .font(LokiFont.uiBold(15))
                }
                .frame(maxWidth: .infinity, minHeight: 32)
            }
            .buttonStyle(.glass)
            .disabled(citations.isEmpty || busy)
            Text("Zelda checks court opinions on CourtListener, and federal statutes and regulations on GovInfo and eCFR. State laws aren't covered yet, and a match doesn't prove the source says what you claim.")
                .font(LokiFont.ui(12, relativeTo: .caption))
                .foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func row(_ r: ZeldaResult) -> some View {
        let look = Self.look(r.status)
        return HStack(alignment: .top, spacing: 10) {
            Image(systemName: look.icon).foregroundStyle(look.color).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(r.input)
                    .font(LokiFont.serif(15))
                    .foregroundStyle(Color.lokiInk)
                    .fixedSize(horizontal: false, vertical: true)
                Text(look.text)
                    .font(LokiFont.ui(13, relativeTo: .footnote))
                    .foregroundStyle(look.color)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(r.matches, id: \.self) { m in
                    if let url = URL(string: m.url), !m.url.isEmpty {
                        Link("\(m.caseName)\(m.dateFiled.count >= 4 ? " (\(m.dateFiled.prefix(4)))" : "") ↗", destination: url)
                            .font(LokiFont.ui(13, relativeTo: .footnote))
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private static func look(_ status: String) -> (icon: String, color: Color, text: String) {
        switch status {
        case "found": ("checkmark.seal.fill", Color.lokiOK, "Found on CourtListener.")
        case "ambiguous": ("questionmark.circle", Color.lokiBrass, "Several cases match. Check which one you mean.")
        case "not_found": ("xmark.octagon", Color.lokiWarn, "Not found. Check it before relying on it.")
        case "invalid": ("exclamationmark.triangle", Color.lokiWarn, "Looks like a citation, but that volume or page doesn't exist.")
        case "busy": ("clock", Color.lokiMuted, "Too many at once. Check again in a minute.")
        case "statute_found": ("checkmark.seal.fill", Color.lokiOK, "Found in the official federal code.")
        case "statute_not_found": ("xmark.octagon", Color.lokiWarn, "That section wasn't found in the official federal code. Check the number.")
        case "statute_check": ("link", Color.lokiBrass, "Looks like a federal statute or regulation. Open it to confirm.")
        default: ("minus.circle", Color.lokiMuted, "Not read as a citation Zelda can check. State laws aren't covered yet.")
        }
    }

    private func check() {
        let current = citations
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do {
                results = try await Zelda.check(current)
                checked = current
            } catch let e as ZeldaError {
                error = e.message
            } catch {
                self.error = Friendly.message(error)
            }
        }
    }
}

// MARK: The conduct check's note

struct ScreenNoteView: View {
    let note: Theodore.ScreenNote
    let onEdit: () -> Void
    let onPostAnyway: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Before this goes up", systemImage: "hand.raised")
                .font(LokiFont.uiBold(15))
                .foregroundStyle(Color.lokiInk)
            Text("It may break the “\(note.rule)” guideline. \(note.fix)")
                .font(LokiFont.serif(16))
                .foregroundStyle(Color.lokiInk)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button(action: onEdit) {
                    Text("Edit it").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 30)
                }
                .buttonStyle(.glassProminent)
                .tint(Color.lokiAccent)
                Button(action: onPostAnyway) {
                    Text("Post anyway").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 30)
                }
                .buttonStyle(.glass)
            }
            Text("Checked by AI on your iPhone. Nothing from the check was saved. You decide; readers can still flag it. You can turn this check off in your profile.")
                .font(LokiFont.ui(12, relativeTo: .caption))
                .foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.lokiWarn.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}


/// The full conversation with Theodore. The typing box stays pinned above the keyboard,
/// so long messages never push it out of view.
struct TheodoreChatScreen: View {
    let chat: TheodoreChat
    @Binding var input: String
    let chips: [(label: String, request: String, writes: Bool)]
    let kind: Post.Kind
    let onAsk: (String) -> Void
    let onWrite: (String) -> Void
    let onChip: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if chat.messages.isEmpty {
                            Text(kind == .bill
                                 ? "Tell Theodore what the bill should do. Ask him questions, or have him write it into your draft."
                                 : "Tell Theodore what you want to argue. Ask him questions, or have him write it into your draft.")
                                .font(LokiFont.serif(16))
                                .foregroundStyle(Color.lokiInk)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        ForEach(chat.messages) { m in
                            HStack(alignment: .top) {
                                if !m.fromTheodore { Spacer(minLength: 40) }
                                Text(m.text)
                                    .font(LokiFont.serif(16))
                                    .foregroundStyle(Color.lokiInk)
                                    .padding(12)
                                    .background(m.fromTheodore ? Color.lokiBrass.opacity(0.12) : Color.lokiAccent.opacity(0.12),
                                                in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .fixedSize(horizontal: false, vertical: true)
                                    .textSelection(.enabled)
                                if m.fromTheodore { Spacer(minLength: 20) }
                            }
                            .id(m.id)
                        }
                        if chat.busy {
                            HStack(spacing: 8) {
                                ProgressView().tint(Color.lokiBrass)
                                Text("Theodore is writing…").font(LokiFont.ui(13)).foregroundStyle(Color.lokiMuted)
                            }
                            .id("busy")
                        }
                        ErrorLine(text: chat.error)
                    }
                    .padding(20)
                }
                .scrollDismissesKeyboard(.interactively)
                .defaultScrollAnchor(.bottom)
                .onChange(of: chat.messages.count) {
                    if let id = chat.messages.last?.id { withAnimation { proxy.scrollTo(id, anchor: .bottom) } }
                }
                .onChange(of: chat.busy) {
                    if chat.busy { withAnimation { proxy.scrollTo("busy", anchor: .bottom) } }
                }
            }
            .safeAreaInset(edge: .bottom) { composer }
            .background(Color.lokiBackground.ignoresSafeArea())
            .navigationTitle("Theodore")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .topBarLeading) {
                    Text("✦ AI · may be wrong").font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiBrass)
                }
            }
        }
        .tint(Color.lokiAccent)
    }

    private var composer: some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(chips, id: \.label) { chip in
                        Button(chip.label) { onChip(chip.label) }
                            .font(LokiFont.ui(13))
                            .buttonStyle(.glass)
                            .disabled(chat.busy)
                    }
                }
                .padding(.horizontal, 14)
            }
            .scrollIndicators(.hidden)
            HStack(alignment: .bottom, spacing: 8) {
                TextField("Ask Theodore", text: $input, prompt: Text("Ask Theodore").foregroundStyle(Color.lokiMuted), axis: .vertical)
                    .font(LokiFont.serif(17))
                    .lineLimit(1...6)
                    .focused($focused)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(Color.lokiSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.lokiLine, lineWidth: 1))
                Menu {
                    Button { send(write: false) } label: { Label("Ask (answer in the chat)", systemImage: "bubble.left") }
                    Button { send(write: true) } label: { Label("Write it into my draft", systemImage: "square.and.pencil") }
                } label: {
                    Image(systemName: "arrow.up").font(.body.weight(.bold)).frame(width: 36, height: 36)
                } primaryAction: {
                    send(write: false)
                }
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.circle)
                .tint(Color.lokiAccent)
                .disabled(chat.busy || input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel("Send. Press and hold to write it into your draft.")
            }
            .padding(.horizontal, 14)
            Text("Tap to ask. Press and hold the arrow to have him write it into your draft.")
                .font(LokiFont.ui(11, relativeTo: .caption2))
                .foregroundStyle(Color.lokiMuted)
        }
        .padding(.vertical, 8)
        .background(.bar)
    }

    private func send(write: Bool) {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        input = ""
        if write { onWrite(text) } else { onAsk(text) }
    }
}
