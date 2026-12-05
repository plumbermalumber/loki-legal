import SwiftUI

/// Under a case Zelda found: one glass button that opens into Theodore's tools.
/// First: break down the court's test (the main one). Then: a full brief, or ask Claude or ChatGPT.
struct CaseActions: View {
    let match: ZeldaResult.Match
    let citation: String
    @State private var split = false
    @State private var studying: CaseStudySheet.Mode?
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var glass

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            GlassEffectContainer(spacing: 10) {
              VStack(alignment: .leading, spacing: 10) {
                if split {
                    piece("Break down the test", symbol: "list.number", tint: .lokiBrass) { studying = .test }
                        .glassEffectID("test", in: glass)
                }
                HStack(spacing: 10) {
                    if !split {
                        piece("Study this case", symbol: "book.closed") {
                            withAnimation(reduceMotion ? nil : .bouncy(duration: 0.45)) { split = true }
                        }
                        .glassEffectID("study", in: glass)
                    } else {
                        piece("Full brief", symbol: "sparkles", tint: .lokiBrass) { studying = .brief }
                            .glassEffectID("theodore", in: glass)
                        Menu {
                            Button { ask(claude: true) } label: { Label("Ask Claude", systemImage: "arrow.up.right") }
                            Button { ask(claude: false) } label: { Label("Ask ChatGPT", systemImage: "arrow.up.right") }
                            ShareLink(item: prompt) { Label("Another app…", systemImage: "square.and.arrow.up") }
                        } label: {
                            label("Ask another AI", symbol: "arrow.up.forward.app", tint: .lokiAccent)
                        }
                        .glassEffect(.regular.interactive(), in: Capsule())
                        .glassEffectID("other", in: glass)
                    }
                }
              }
            }
            if split {
                Text("Uses AI. Break down the test: what the court's test is, why it exists, how hard it is to pass, and how the court applied each part. Theodore reads the opinion on this iPhone. Other AI apps get the case name and link, under their own privacy terms.")
                    .font(LokiFont.ui(11, relativeTo: .caption2)).foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
        }
        .sheet(item: $studying) { mode in CaseStudySheet(match: match, mode: mode) }
    }

    private var prompt: String {
        let year = match.dateFiled.count >= 4 ? " (\(match.dateFiled.prefix(4)))" : ""
        return """
        Brief this case for me: \(match.caseName)\(year), \(citation). Public record: \(match.url)
        Start by breaking down the test the court used: name it, where it comes from, who has the burden and how hard it is to pass (for example strict scrutiny vs rational basis), why courts use it, then each element: what it asks, why it's there, how the court applied it, and what it found. Then brief it: Court and posture, Facts, Question presented, Holding, Reasoning, Rule, Separate opinions, Why it matters. Explain legal terms in plain English. Tell me if you're unsure of anything, and don't invent quotes.
        """
    }

    private func ask(claude: Bool) {
        var parts = URLComponents(string: claude ? "https://claude.ai/new" : "https://chatgpt.com/")!
        parts.queryItems = [URLQueryItem(name: "q", value: prompt)]
        if let url = parts.url { openURL(url) }
    }

    private func piece(_ title: String, symbol: String, tint: Color = .lokiInk, action: @escaping () -> Void) -> some View {
        Button(action: action) { label(title, symbol: symbol, tint: tint) }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: Capsule())
    }

    private func label(_ title: String, symbol: String, tint: Color) -> some View {
        Label(title, systemImage: symbol)
            .font(LokiFont.uiBold(13, relativeTo: .footnote))
            .foregroundStyle(tint)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .padding(.horizontal, 14)
            .frame(minHeight: 36)
            .contentShape(Capsule())
    }
}

/// Theodore's test breakdown or brief of the real opinion, then questions about it. Nothing is saved.
struct CaseStudySheet: View {
    enum Mode: String, Identifiable { case test, brief; var id: String { rawValue } }
    let match: ZeldaResult.Match
    let mode: Mode
    @Environment(\.dismiss) private var dismiss
    @State private var opinion: Zelda.Opinion?
    @State private var test: String?
    @State private var brief: String?
    @State private var turns: [(q: String, a: String)] = []
    @State private var question = ""
    @State private var working = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(match.caseName).font(LokiFont.serifBold(22)).foregroundStyle(Color.lokiInk)
                        if let url = URL(string: match.url) {
                            Link("Read the opinion on CourtListener ↗", destination: url).font(LokiFont.ui(13))
                        }
                    }
                    if !Theodore.isReady {
                        Text(Theodore.availability.message)
                            .font(LokiFont.ui(14)).foregroundStyle(Color.lokiMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    ErrorLine(text: error)
                    if let test, let opinion { answer("The test, broken down", test, opinion: opinion) }
                    if let brief, let opinion { answer("Case brief", brief, opinion: opinion) }
                    if let doing {
                        HStack(spacing: 8) {
                            ProgressView().tint(Color.lokiBrass)
                            Text(opinion == nil ? "Zelda is getting the opinion…"
                                 : doing == .test ? "Theodore is taking the test apart. This can take a minute…"
                                 : "Theodore is writing a full brief. This can take a minute…")
                                .font(LokiFont.ui(13)).foregroundStyle(Color.lokiMuted)
                        }
                    } else if opinion != nil && (test == nil || brief == nil) {
                        Button { Task { await run(test == nil ? .test : .brief) } } label: {
                            Label(test == nil ? "Break down the test too" : "Write the full brief too", systemImage: "sparkles")
                                .font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                        }
                        .buttonStyle(.glass)
                    }
                    ForEach(Array(turns.enumerated()), id: \.offset) { _, t in
                        Text(t.q).font(LokiFont.uiBold(15)).foregroundStyle(Color.lokiInk)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                        if let opinion { answer("Theodore", t.a, opinion: opinion) }
                    }
                    if test != nil || brief != nil {
                        LokiField(label: "Ask about this case", text: $question,
                                  prompt: "e.g. Why strict scrutiny and not rational basis?", axis: .vertical, lines: 1...4)
                        Button { ask() } label: {
                            Text(working ? "Thinking…" : "Ask").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                        }
                        .buttonStyle(.glassProminent)
                        .tint(Color.lokiAccent)
                        .disabled(question.trimmingCharacters(in: .whitespacesAndNewlines).count < 3 || working || doing != nil)
                    }
                    Text("Study help, not legal advice. Nothing here is saved.")
                        .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                }
                .padding(20)
            }
            .lokiBackdrop()
            .scrollDismissesKeyboard(.interactively)
            .keyboardDoneButton()
            .navigationTitle(mode == .test ? "The court's test" : "Study this case")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .task { await start() }
    }

    private func answer(_ title: String, _ text: String, opinion: Zelda.Opinion) -> some View {
        let share = Theodore.excerpt(opinion, room: Theodore.inputLimit).share
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(title, systemImage: "sparkles").font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiBrass)
                Spacer()
                Badge(label: "AI-written", symbol: "✦", tint: .lokiBrass)
            }
            // Bold headings (**Facts**) show as bold.
            Text((try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text))
                .font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            Text(share >= 100
                 ? "From the full opinion text. May be wrong; check the opinion."
                 : "A long opinion: Theodore read about \(max(share, 1))% at a time, picking the parts about the test and any dissent. May be wrong; check the opinion.")
                .font(LokiFont.ui(11, relativeTo: .caption2)).foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .lokiSurface()
    }

    @State private var doing: Mode?

    private func start() async {
        guard Theodore.isReady, opinion == nil, doing == nil else { return }
        await run(mode)
    }

    private func run(_ m: Mode) async {
        guard doing == nil else { return }
        doing = m
        error = nil
        defer { doing = nil }
        do {
            let o: Zelda.Opinion
            if let opinion { o = opinion } else { o = try await Zelda.opinion(match.url); opinion = o }
            switch m {
            case .test: test = try await Theodore.breakDownTest(o)
            case .brief: brief = try await Theodore.briefCase(o)
            }
        } catch let e as ZeldaError {
            error = e.message
        } catch {
            self.error = Theodore.friendly(error)
        }
    }

    private func ask() {
        guard let opinion else { return }
        let q = question.trimmingCharacters(in: .whitespacesAndNewlines)
        let history = turns.suffix(3).map { "Q: \($0.q)\nA: \($0.a)" }.joined(separator: "\n")
        working = true
        error = nil
        Task {
            do {
                let a = try await Theodore.askAboutCase(opinion, question: q, history: history)
                turns.append((q, a))
                question = ""
            } catch {
                self.error = Theodore.friendly(error)
            }
            working = false
        }
    }
}
