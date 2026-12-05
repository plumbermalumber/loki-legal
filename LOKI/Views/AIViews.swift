import SwiftUI

// MARK: Theodore, writing with you

/// Theodore's card at the top of Write, in AI-assisted mode. The conversation itself
/// opens full screen.
struct TheodorePanel: View {
    @Binding var draft: PostDraft
    @State private var chat: TheodoreChat
    @State private var undo: PostDraft?
    @State private var chatting = false

    init(draft: Binding<PostDraft>, storageKey: String) {
        _draft = draft
        _chat = State(initialValue: TheodoreChat(storageKey: storageKey))
    }

    var body: some View {
        Card {
            HStack(alignment: .firstTextBaseline) {
                Text("Theodore")
                    .font(LokiFont.serifBold(19, relativeTo: .headline))
                    .foregroundStyle(Color.lokiInk)
                Text("✦ \(Theodore.modelName) \(Theodore.whereLabel) · may be wrong")
                    .font(LokiFont.ui(12, relativeTo: .caption))
                    .foregroundStyle(Color.lokiBrass)
            }

            if !Theodore.isReady {
                Text(Theodore.availability.message)
                    .font(LokiFont.ui(14))
                    .foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                if let last = chat.messages.last(where: \.fromTheodore) {
                    Text(last.text)
                        .font(LokiFont.serif(15))
                        .foregroundStyle(Color.lokiInk)
                        .lineLimit(6)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.lokiBrass.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                } else {
                    Text("Talk it through with Theodore, and he can fill out this whole form for you.")
                        .font(LokiFont.serif(15))
                        .foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if chat.busy {
                    HStack(spacing: 8) {
                        ProgressView().tint(Color.lokiBrass)
                        Text("Theodore is working…").font(LokiFont.ui(13)).foregroundStyle(Color.lokiMuted)
                    }
                }
                ErrorLine(text: chat.error)

                Button { chatting = true } label: {
                    Label(chat.hasTalked ? "Continue with Theodore" : "Talk with Theodore", systemImage: "bubble.left.and.text.bubble.right")
                        .font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glassProminent)
                .tint(Color.lokiAccent)

                if chat.hasTalked {
                    Button { fill() } label: {
                        Label("Fill out my form from our chat", systemImage: "list.bullet.rectangle.portrait")
                            .font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.glass)
                    .disabled(chat.busy)
                }

                if undo != nil {
                    Button {
                        if let undo { draft = undo }
                        undo = nil
                    } label: {
                        Label("Undo Theodore's changes", systemImage: "arrow.uturn.backward").font(LokiFont.ui(14))
                    }
                }
                Text("Theodore never invents citations; he marks [citation needed] instead. Nothing posts until you publish, and using him labels your post AI-assisted.")
                    .font(LokiFont.ui(12, relativeTo: .caption))
                    .foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onAppear { chat.prewarm() }
        .sheet(isPresented: $chatting) {
            TheodoreChatScreen(chat: chat, draft: $draft, onFill: fill, onWrite: write)
        }
    }

    private func markUsed() {
        draft.aiAssisted = true
        draft.theodoreUsed = true
    }

    /// Put the conversation into the form.
    func fill() {
        markUsed()
        Task {
            guard let f = await chat.fillForm(from: draft) else { return }
            undo = draft
            Self.apply(f, to: &draft)
        }
    }

    func write(_ request: String) {
        markUsed()
        Task {
            guard let result = await chat.write(request, from: draft) else { return }
            undo = draft
            if !result.title.isEmpty { draft.title = String(result.title.prefix(140)) }
            if !result.thesis.isEmpty { draft.thesis = result.thesis }
            if !result.body.isEmpty { draft.body = result.body }
        }
    }

    /// Copies Theodore's form into the draft, matching each choice to LOKI's lists.
    static func apply(_ f: FormFill, to d: inout PostDraft) {
        func pick(_ value: String, from options: [String]) -> String? {
            let v = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !v.isEmpty else { return nil }
            return options.first { $0.lowercased() == v }
                ?? options.first { $0.lowercased().contains(v) || v.contains($0.lowercased()) }
        }
        if d.isEmpty { d.kind = f.kind.lowercased().contains("bill") ? .bill : .argument }
        if !f.title.isEmpty { d.title = String(f.title.prefix(140)) }
        if let c = pick(f.category, from: Legal.groups.flatMap { $0.categories }) { d.category = c }
        if let level = pick(f.level, from: Legal.levels.map { $0.name }) { d.level = level }
        if let state = pick(f.state, from: Legal.states) { d.state = state }
        if !f.city.isEmpty && d.level == "Local" { d.city = f.city }
        if let type = pick(f.lawType, from: Legal.lawTypes.map { $0.name } + ["Other", "Not sure"]) { d.lawType = type }
        let law = f.lawName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !law.isEmpty && law.lowercased() != "not sure" { d.lawName = law }
        if !f.thesis.isEmpty { d.thesis = f.thesis }
        if !f.body.isEmpty { d.body = f.body }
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
                Text("Off in Private mode, because checking sends the citation text to CourtListener. Turn Private mode off in Settings to use Zelda.")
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
                        if m.url.hasPrefix("https://www.courtlistener.com/opinion/") {
                            CaseActions(match: m, citation: r.citation.isEmpty ? r.input : r.citation)
                                .padding(.top, 4)
                        }
                    }
                }
            }
        }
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
            Text("Checked by AI \(Theodore.whereLabel). Nothing from the check was saved. You decide; readers can still flag it. You can turn this check off in Settings (the gear, top right).")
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
    @Binding var draft: PostDraft
    let onFill: () -> Void
    let onWrite: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var input = ""
    @State private var offerFill = false

    private var chips: [(label: String, action: () -> Void)] {
        var list: [(label: String, action: () -> Void)] = [
            ("Stress-test it", { Task { await chat.stressTest(draft) } }),
            ("Strongest counterargument", { Task { await chat.counterargument(draft) } })
        ]
        if draft.kind == .bill {
            list.insert(("Is it one subject?", { Task { await chat.checkSubject(draft) } }), at: 0)
            list.append(("Run scenarios", { Task { await chat.ask("Walk through three realistic scenarios showing how this bill would work, including one where it could go wrong.", about: draft) } }))
            list.append(("Constitutional problems?", { Task { await chat.ask("What constitutional problems could this bill face?", about: draft) } }))
            if !draft.body.isEmpty {
                list.append(("Format as a bill", { onWrite("Rewrite the bill text into proper bill format with numbered sections. Keep its substance and wording as close as possible; only organize and format it.") }))
            }
        } else {
            list.append(("Tighten the thesis", { onWrite("Tighten the thesis into one sharp sentence. Keep the text as it is.") }))
        }
        list.append(("Write the text", { onWrite(draft.kind == .bill ? "Draft the bill from what we've discussed." : "Write a first draft from what we've discussed.") }))
        return list
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        bubble(TheodoreChat.welcome, fromTheodore: true)
                        ForEach(chat.messages) { m in
                            bubble(m.text, fromTheodore: m.fromTheodore).id(m.id)
                        }
                        if chat.busy {
                            HStack(spacing: 8) {
                                ProgressView().tint(Color.lokiBrass)
                                Text("Theodore is working…").font(LokiFont.ui(13)).foregroundStyle(Color.lokiMuted)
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
            .lokiBackdrop()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 0) {
                        Text("Theodore").font(LokiFont.uiBold(16, relativeTo: .headline)).foregroundStyle(Color.lokiInk)
                        Text("✦ \(Theodore.modelName) \(Theodore.whereLabel) · may be wrong").font(LokiFont.ui(11, relativeTo: .caption2)).foregroundStyle(Color.lokiBrass)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { finish() }
                }
            }
            .confirmationDialog("Put this conversation into your form?", isPresented: $offerFill, titleVisibility: .visible) {
                Button("Fill out my form") { onFill(); dismiss() }
                Button("Not now") { dismiss() }
            } message: {
                Text("Theodore fills in the title, category, jurisdiction, thesis and text from what you discussed. You can review everything and undo it.")
            }
        }
        .tint(Color.lokiAccent)
        .onAppear { chat.prewarm() }
    }

    private func finish() {
        if chat.unfilled && chat.hasTalked && !chat.busy { offerFill = true } else { dismiss() }
    }

    private func bubble(_ text: String, fromTheodore: Bool) -> some View {
        HStack(alignment: .top) {
            if !fromTheodore { Spacer(minLength: 40) }
            Text(text)
                .font(LokiFont.serif(16))
                .foregroundStyle(Color.lokiInk)
                .padding(12)
                .background(fromTheodore ? Color.lokiBrass.opacity(0.12) : Color.lokiAccent.opacity(0.12),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            if fromTheodore { Spacer(minLength: 20) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel((fromTheodore ? "Theodore: " : "You: ") + text)
    }

    private var composer: some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    Button { onFill() } label: {
                        Label("Fill out my form", systemImage: "list.bullet.rectangle.portrait").font(LokiFont.uiBold(13))
                    }
                    .buttonStyle(.glassProminent)
                    .tint(Color.lokiAccent)
                    .disabled(chat.busy || !chat.hasTalked)
                    ForEach(Array(chips.enumerated()), id: \.offset) { _, chip in
                        Button(chip.label, action: chip.action)
                            .font(LokiFont.ui(13))
                            .buttonStyle(.glass)
                            .disabled(chat.busy)
                    }
                }
                .padding(.horizontal, 14)
            }
            .scrollIndicators(.hidden)
            HStack(alignment: .bottom, spacing: 8) {
                TextField("Message Theodore", text: $input, prompt: Text("Message Theodore").foregroundStyle(Color.lokiMuted), axis: .vertical)
                    .font(LokiFont.serif(17))
                    .lineLimit(1...6)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .lokiGlass(RoundedRectangle(cornerRadius: 18, style: .continuous))
                Button { send() } label: {
                    Image(systemName: "arrow.up").font(.body.weight(.bold)).frame(width: 36, height: 36)
                }
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.circle)
                .tint(Color.lokiAccent)
                .disabled(chat.busy || input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel("Send")
            }
            .padding(.horizontal, 14)
        }
        .padding(.vertical, 8)
        .background(.bar)
    }

    private func send() {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        input = ""
        hideKeyboard()
        Task { await chat.ask(text, about: draft) }
    }
}
