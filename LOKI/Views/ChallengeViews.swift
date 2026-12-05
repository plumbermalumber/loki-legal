import SwiftUI

/// Challenge me: pick the kind of thing you want to argue against, get a shuffled list, and make
/// the case the other way. Either a member's post (your answer is posted publicly, for others
/// to vote on) or a practice piece Theodore writes, just for fun (never posted).
struct ChallengeSheet: View {
    enum Source: String, CaseIterable, Identifiable {
        case members = "A member's post", theodore = "One Theodore writes"
        var id: String { rawValue }
    }
    enum KindChoice: String, CaseIterable, Identifiable {
        case either = "Either", arguments = "Arguments", bills = "Bills"
        var id: String { rawValue }
        var kind: Post.Kind? { self == .arguments ? .argument : self == .bills ? .bill : nil }
    }

    let onOpen: (UUID) -> Void
    let onArgue: (Post) -> Void

    @Environment(Library.self) private var library
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var source: Source = .members
    @State private var topics: [String] = []
    @State private var kindChoice: KindChoice = .either
    @State private var rating: Library.Rating = .any
    @State private var found: [Post] = []
    @State private var showFound = false
    @State private var nothing = false

    // Theodore's practice piece
    @State private var practice: TheodoreDraft?
    @State private var practiceTopic = ""
    @State private var rebuttal = ""
    @State private var feedback: String?
    @State private var working = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Pick what you'd like to argue against. LOKI finds every match, shuffled, and you make the best case the other way.")
                        .font(LokiFont.serif(17)).foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)

                    Picker("Challenge", selection: $source) {
                        ForEach(Source.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    Card {
                        SectionLabel(text: "Topics")
                        Text(topics.isEmpty ? "Any topic. Pick some to stay in your field or follow your curiosity." : "Only these. Starts with your interests.")
                            .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                        InterestPicker(selected: $topics, showCount: false)
                        SectionLabel(text: "Arguments or bills")
                        Picker("Type", selection: $kindChoice) {
                            ForEach(KindChoice.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        if source == .members {
                            SectionLabel(text: "How readers rated it")
                            Picker("Rating", selection: $rating) {
                                ForEach(Library.Rating.allCases) { Text($0.rawValue).tag($0) }
                            }
                            .pickerStyle(.menu)
                            .tint(Color.lokiAccent)
                            Text("Split 50/50 means readers are evenly divided: the hardest ones to call.")
                                .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                        }
                    }

                    if source == .members {
                        if nothing {
                            Text("Nothing fits those choices yet. Try fewer topics or a different rating.")
                                .font(LokiFont.ui(14)).foregroundStyle(Color.lokiMuted)
                        }
                    } else {
                        theodoreArea
                    }
                }
                .padding(20)
                .padding(.bottom, 20)
            }
            .lokiBackdrop()
            // The main button stays in sight at the bottom, whatever you've scrolled to.
            .safeAreaInset(edge: .bottom) { findBar }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Challenge me")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
            .keyboardDoneButton()
        }
        .onAppear {
            if topics.isEmpty {
                topics = Legal.current(model.profile?.interests ?? [])
            }
        }
        .onChange(of: source) { found = []; nothing = false; error = nil }
        .sheet(isPresented: $showFound) {
            ChallengeResults(posts: found,
                             onShuffle: { found.shuffle() },
                             onRead: { id in showFound = false; dismiss(); onOpen(id) },
                             onArgue: { post in showFound = false; dismiss(); onArgue(post) })
        }
    }

    @ViewBuilder private var findBar: some View {
        VStack(spacing: 0) {
            if source == .members {
                PrimaryButton(title: "Find matches") {
                    found = library.randomPosts(groups: Set(topics), kind: kindChoice.kind, rating: rating)
                    nothing = found.isEmpty
                    showFound = !found.isEmpty
                }
            } else if Theodore.isReady {
                PrimaryButton(title: practice == nil ? "Have Theodore write one" : "Write a different one", busy: working && practice == nil) {
                    write()
                }
                .disabled(working)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 6)
        // Fades into the page behind it instead of a white band.
        .background {
            LinearGradient(colors: [Color.lokiBackground.opacity(0), Color.lokiBackground.opacity(0.9)],
                           startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
        }
    }

    // MARK: One Theodore writes

    @ViewBuilder private var theodoreArea: some View {
        Card {
            Label("Just for fun", systemImage: "sparkles")
                .font(LokiFont.uiBold(15)).foregroundStyle(Color.lokiBrass)
            Text("Theodore writes something for you to argue against. It's AI, so it might be weak, wrong or a little odd. We understand it might be bad; we challenge you to make your answer great. It's practice only: nothing here is posted, and it's not legal advice.")
                .font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
                .fixedSize(horizontal: false, vertical: true)
        }
        if !Theodore.isReady {
            Text(Theodore.availability.message)
                .font(LokiFont.ui(14)).foregroundStyle(Color.lokiMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        ErrorLine(text: error)
        if let piece = practice {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(practiceTopic.uppercased()).font(LokiFont.uiBold(11, relativeTo: .caption2)).tracking(0.8).foregroundStyle(Color.lokiMuted)
                    Spacer()
                    Badge(label: "AI-written", symbol: "✦", tint: .lokiBrass)
                }
                Text(piece.title).font(LokiFont.serifBold(19)).foregroundStyle(Color.lokiInk)
                Text(piece.thesis).font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk.opacity(0.85))
                Text(piece.body).font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                Text("✦ \(Theodore.modelName) \(Theodore.whereLabel) · may be wrong")
                    .font(LokiFont.ui(11, relativeTo: .caption2)).foregroundStyle(Color.lokiBrass)
            }
            .padding(16)
            .lokiSurface()

            LokiField(label: "Your case against it", text: $rebuttal, prompt: "Make the strongest argument the other way", axis: .vertical, lines: 5...16)
            HStack(spacing: 10) {
                Button {
                    judge(piece)
                } label: {
                    Text("How did I do?").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glassProminent)
                .tint(Color.lokiAccent)
                .disabled(rebuttal.trimmingCharacters(in: .whitespacesAndNewlines).count < 20 || working)
            }
            if working && practice != nil {
                HStack(spacing: 8) {
                    ProgressView().tint(Color.lokiBrass)
                    Text("Theodore is reading your answer…").font(LokiFont.ui(13)).foregroundStyle(Color.lokiMuted)
                }
            }
            if let feedback {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label("Theodore's take", systemImage: "sparkles").font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiBrass)
                        Spacer()
                        Badge(label: "AI-written", symbol: "✦", tint: .lokiBrass)
                    }
                    Text(feedback).font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("May be wrong. You decide.").font(LokiFont.ui(11, relativeTo: .caption2)).foregroundStyle(Color.lokiMuted)
                }
                .padding(14)
                .lokiSurface()
            }
        }
    }

    private func write() {
        // A whole area picks one of its topics at random; a specific topic is used as is.
        let choices = topics.isEmpty ? Legal.groups.map { $0.name } : topics
        let choice = choices.randomElement() ?? "Constitutional"
        let category = Legal.groups.first { $0.name == choice }.map { Legal.interestTopics(in: $0.name).randomElement() ?? choice } ?? choice
        let bill = kindChoice == .bills || (kindChoice == .either && Bool.random())
        working = true
        error = nil
        feedback = nil
        rebuttal = ""
        Task {
            do {
                practice = try await Theodore.practicePiece(category: category, bill: bill)
                practiceTopic = (bill ? "Bill · " : "") + category
            } catch {
                self.error = Theodore.friendly(error)
            }
            working = false
        }
    }

    private func judge(_ piece: TheodoreDraft) {
        working = true
        error = nil
        Task {
            do {
                feedback = try await Theodore.judgeRebuttal(title: piece.title, text: piece.body, rebuttal: rebuttal)
            } catch {
                self.error = Theodore.friendly(error)
            }
            working = false
        }
    }
}

/// Challenge me's matches, in their own card over the form: scroll through and pick one.
struct ChallengeResults: View {
    let posts: [Post]
    let onShuffle: () -> Void
    let onRead: (UUID) -> Void
    let onArgue: (Post) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Your answer is posted publicly as its own argument, linked to the one you pick, so readers can vote on it.")
                        .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(posts) { post in
                        VStack(alignment: .leading, spacing: 10) {
                            PostCard(post: post)
                            HStack(spacing: 10) {
                                Button { onRead(post.id) } label: {
                                    Text("Read it first").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                                }
                                .buttonStyle(.glass)
                                Button { onArgue(post) } label: {
                                    Text("Argue against it").font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                                }
                                .buttonStyle(.glassProminent)
                                .tint(Color.lokiAccent)
                            }
                        }
                    }
                }
                .padding(20)
            }
            .lokiBackdrop()
            .navigationTitle(posts.count == 1 ? "1 match" : "\(posts.count) matches")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Back") { dismiss() } }
                if posts.count > 1 {
                    ToolbarItem(placement: .primaryAction) {
                        Button { withAnimation { onShuffle() } } label: { Image(systemName: "shuffle") }
                            .accessibilityLabel("Shuffle")
                    }
                }
            }
        }
        .presentationDetents([.large])
    }
}

/// On a post: the argument it answers, and the ones that answer it.
struct ChallengeLinks: View {
    let post: Post
    @Environment(Library.self) private var library
    @State private var practicing = false

    var body: some View {
        let answers = library.challenges(of: post.id)
        VStack(alignment: .leading, spacing: 10) {
            if let target = post.challengesID {
                NavigationLink(value: target) {
                    Label("Argues against: \(post.challengesTitle ?? "another post")", systemImage: "arrow.uturn.left")
                        .font(LokiFont.uiBold(14))
                        .multilineTextAlignment(.leading)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.lokiAccent)
            }
            if !answers.isEmpty {
                SectionLabel(text: "Arguments against this · \(answers.count)")
                ForEach(answers.prefix(5)) { a in
                    NavigationLink(value: a.id) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(a.title).font(LokiFont.serifBold(15)).foregroundStyle(Color.lokiInk)
                                    .lineLimit(2).multilineTextAlignment(.leading)
                                Text("\(a.byline) · \(a.soundCount) sound · \(a.unsoundCount) not sound")
                                    .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Color.lokiMuted)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                if answers.count > 5 {
                    Text("And \(answers.count - 5) more.").font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                }
            }
            if !post.isMine && !post.hidden && !post.unpublished {
                Button { practicing = true } label: {
                    Label("Argue against it", systemImage: "arrow.left.arrow.right")
                        .font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glass)
                Text("Private practice: only you see it. To help the author fix this one, mark it up instead.")
                    .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .sheet(isPresented: $practicing) { ArguePracticeSheet(post: post) }
    }
}

/// Suggestions the author kept, shown openly unless the author turned it off.
struct ShapedByCommunity: View {
    let post: Post
    @Environment(Library.self) private var library
    @State private var changes: [Library.Change] = []

    var body: some View {
        Group {
            if !changes.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel(text: "Shaped by the community · \(changes.count)")
                    Text(post.showChanges
                         ? "Suggestions from anonymous reviewers that the author kept. LOKI shows these by default, to be open about how the work changed."
                         : "Only you can see this list: you turned off showing it. Change that in Revise.")
                        .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(changes.prefix(10)) { c in
                        VStack(alignment: .leading, spacing: 4) {
                            if let original = c.original, !original.isEmpty {
                                Text(original).font(LokiFont.serif(14)).strikethrough().foregroundStyle(Color.lokiMuted)
                            }
                            Text(c.suggestion).font(LokiFont.serif(15)).foregroundStyle(Color.lokiInk)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        Divider().overlay(Color.lokiLine)
                    }
                }
            }
        }
        .task(id: post.acceptedMarkupCount) { changes = await library.changes(post.id) }
    }
}
