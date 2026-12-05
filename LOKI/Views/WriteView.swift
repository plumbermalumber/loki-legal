import SwiftUI

/// Write an argument or a single-subject bill, or revise one you posted.
/// New drafts save on this iPhone as you type.
struct WriteView: View {
    let editing: Post?
    let onDone: (UUID) -> Void

    @Environment(Library.self) private var library
    @Environment(AppModel.self) private var model
    @State private var draft: PostDraft
    @State private var screenNote: Theodore.ScreenNote?
    @State private var postAnyway = false
    @AppStorage(PrivateMode.key) private var privateMode = false
    @State private var busy = false
    @State private var error: String?
    @State private var showGuidelines = false
    @State private var confirmClear = false
    @State private var confirmFresh = false

    init(editing: Post? = nil, onDone: @escaping (UUID) -> Void) {
        self.editing = editing
        self.onDone = onDone
        // Unsaved revisions come back exactly as you left them.
        _draft = State(initialValue: editing.map { DraftStore.loadRevision($0.id) ?? PostDraft(from: $0) } ?? DraftStore.load())
    }

    private var bill: Bool { draft.kind == .bill }
    private var aiLocked: Bool { editing?.aiAssisted == true || draft.theodoreUsed }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if privateMode {
                Label("Private mode: this draft stays on your iPhone until you publish. Theodore runs here too.", systemImage: "lock.iphone")
                    .font(LokiFont.ui(13, relativeTo: .footnote))
                    .foregroundStyle(Color.lokiAccent)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if editing == nil, draft.challenges != nil { challengeBanner }
            if editing == nil { intro }
            if editing == nil { ImportDocumentCard(draft: $draft) }
            aiChoice
            if draft.aiAssisted == true {
                TheodorePanel(draft: $draft, storageKey: DraftStore.chatKey(for: editing?.id))
            }
            field(bill ? "Short title" : "Title",
                  text: $draft.title,
                  prompt: bill ? "e.g. The Geofence Warrant Ban Act" : "e.g. Geofence warrants are general warrants")
            categoryField
            jurisdiction
            lawField
            VStack(alignment: .leading, spacing: 6) {
                field(bill ? "What this bill does (one sentence)" : "Thesis",
                      text: $draft.thesis,
                      prompt: bill ? "e.g. Bans geofence warrants in this state" : "Your claim, in a sentence or two",
                      vertical: true, lines: 2...5)
                if bill {
                    Text("LOKI only takes single-subject bills: one bill, one topic, nothing tucked inside. Not sure yours qualifies? Ask Theodore “Is it one subject?”")
                        .font(LokiFont.ui(12, relativeTo: .caption))
                        .foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                field(bill ? "Bill text" : "Argument",
                      text: $draft.body,
                      prompt: bill ? "Section 1. Short title..." : "Lead with the thesis, then make the case.",
                      vertical: true, lines: 8...40)
                WritingAid(draft: $draft)
            }
            VStack(alignment: .leading, spacing: 6) {
                field("Citations (optional, one per line)", text: $draft.citationsText,
                      prompt: "e.g. Carpenter v. United States, 585 U.S. 296 (2018)", vertical: true, lines: 2...10)
                Toggle(isOn: $draft.attests) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("I checked every citation myself.").font(LokiFont.ui(14)).foregroundStyle(Color.lokiInk)
                        Text("Adds an “Author attests” mark.").font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                    }
                }
                if !draft.citations.isEmpty {
                    if draft.aiAssisted == true {
                        Label("AI sometimes invents citations. Have Zelda look them up.", systemImage: "exclamationmark.magnifyingglass")
                            .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiBrass)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    ZeldaPanel(citations: draft.citations)
                        .padding(.vertical, 4)
                }
            }
            postAs
            Toggle(isOn: $draft.inProgress) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Still working on it").font(LokiFont.ui(14)).foregroundStyle(Color.lokiInk)
                    Text("Adds a Work in progress badge, so readers know to give feedback while you finish. Turn it off when it's done.")
                        .font(LokiFont.ui(12, relativeTo: .caption))
                        .foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Toggle(isOn: $draft.votesOnly) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Votes only").font(LokiFont.ui(14)).foregroundStyle(Color.lokiInk)
                    Text("Readers can vote sound or not sound, but can't mark it up or suggest edits.")
                        .font(LokiFont.ui(12, relativeTo: .caption))
                        .foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if !draft.votesOnly {
                Toggle(isOn: $draft.showChanges) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Show the suggestions I keep").font(LokiFont.ui(14)).foregroundStyle(Color.lokiInk)
                        Text("On by default, so readers can see how the community shaped your work. Reviewers stay anonymous. We always try to be transparent; you can turn this off.")
                            .font(LokiFont.ui(12, relativeTo: .caption))
                            .foregroundStyle(Color.lokiMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            privilegeNote
            submitArea
        }
        .onChange(of: draft) { _, new in
            // Always saving, so nothing is lost.
            if let editing { DraftStore.saveRevision(new, for: editing.id) } else { DraftStore.save(new) }
        }
        .sheet(isPresented: $showGuidelines) { InfoSheet(page: .guidelines) }
    }

    // MARK: Sections

    private var challengeBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Challenge", systemImage: "arrow.left.arrow.right")
                .font(LokiFont.uiBold(13, relativeTo: .footnote)).foregroundStyle(Color.lokiAccent)
            Text("You're arguing against “\(draft.challengesTitle)”. Make the strongest case the other way; it's posted as its own argument, linked to theirs, for readers to vote on.")
                .font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
                .fixedSize(horizontal: false, vertical: true)
            Button("Write it as a regular post instead") {
                draft.challenges = nil
                draft.challengesTitle = ""
            }
            .font(LokiFont.ui(13))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lokiSurface(rim: .lokiAccent)
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("What are you writing?", selection: $draft.kind) {
                Text("Argument").tag(Post.Kind.argument)
                Text("Bill").tag(Post.Kind.bill)
            }
            .pickerStyle(.segmented)
            Text(bill
                 ? "One bill, one subject. Congress bundles unrelated issues together; LOKI doesn't."
                 : "Write it so a lawyer could use it. Lead with the thesis; citations are optional.")
                .font(LokiFont.serif(16))
                .foregroundStyle(Color.lokiInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var aiChoice: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Did AI help write this?").font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiInk)
            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    aiOption("✦ AI-assisted", value: true)
                    aiOption("✍ Written without AI", value: false)
                }
            }
            if aiLocked {
                Label(aiExplanation, systemImage: "lock.fill")
                    .font(LokiFont.ui(13, relativeTo: .footnote))
                    .foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
                if editing == nil && draft.theodoreUsed {
                    Button("Start fresh without AI") { confirmFresh = true }
                        .font(LokiFont.uiBold(14))
                        .confirmationDialog("Start a new draft without AI?", isPresented: $confirmFresh, titleVisibility: .visible) {
                            Button("Clear this draft", role: .destructive) {
                                draft = PostDraft()
                                draft.aiAssisted = false
                                DraftStore.clear()
                            }
                            Button("Cancel", role: .cancel) {}
                        } message: {
                            Text("This draft had AI help, so it can't be relabeled. Clearing it lets you write one on your own.")
                        }
                }
            } else {
                Text(aiExplanation)
                    .font(LokiFont.ui(13, relativeTo: .footnote))
                    .foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func aiOption(_ title: String, value: Bool) -> some View {
        let selected = draft.aiAssisted == value
        return Button {
            withAnimation(.smooth(duration: 0.25)) { draft.aiAssisted = value }
        } label: {
            Text(title)
                .font(LokiFont.uiBold(14))
                .foregroundStyle(selected ? Color.lokiInk : Color.lokiMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(selected ? .regular.tint(Color.lokiBrass.opacity(0.35)).interactive() : .regular.interactive(), in: Capsule())
        .opacity(aiLocked && !selected ? 0.45 : 1)
        .disabled(aiLocked)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var aiExplanation: String {
        if draft.theodoreUsed { return "Theodore helped with this draft, so it's labeled AI-assisted." }
        if aiLocked { return "AI-assisted posts keep their label." }
        switch draft.aiAssisted {
        case .some(true):
            return "Labeled AI-assisted. Choose this if any AI helped, including Theodore, ChatGPT or Claude."
        case .some(false):
            return "Labeled Written without AI. It's your own statement; LOKI can't verify it."
        case .none:
            return "Tell readers honestly. Both are welcome and judged the same way."
        }
    }

    private var categoryField: some View {
        menuField("Category", value: draft.category, placeholder: "Choose one") {
            ForEach(Legal.groups.indices, id: \.self) { i in
                Section(Legal.groups[i].name) {
                    ForEach(Legal.groups[i].categories, id: \.self) { c in
                        Button(c) { draft.category = c }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var jurisdiction: some View {
        VStack(alignment: .leading, spacing: 12) {
            menuField("Where does the law come from?", value: draft.level, placeholder: "Choose a level") {
                ForEach(Legal.levels.indices, id: \.self) { i in
                    Button {
                        draft.level = Legal.levels[i].name
                    } label: {
                        Text(Legal.levels[i].name)
                        Text(Legal.levels[i].explanation)
                    }
                }
            }
            if let explanation = Legal.levels.first(where: { $0.name == draft.level })?.explanation {
                Text(explanation)
                    .font(LokiFont.ui(13, relativeTo: .footnote))
                    .foregroundStyle(Color.lokiMuted)
            }
            switch draft.level {
            case "Federal":
                menuField("Which court's precedent matters most? (optional)", value: draft.court, placeholder: "Not sure") {
                    Button("Not sure") { draft.court = "" }
                    ForEach(Legal.federalCourts, id: \.self) { c in Button(c) { draft.court = c } }
                }
            case "State":
                stateMenu
            case "Local":
                field("City or county", text: $draft.city, prompt: "e.g. Austin")
                stateMenu
            case "Tribal":
                field("Nation (optional)", text: $draft.nation, prompt: "e.g. Cherokee Nation")
            default:
                EmptyView()
            }
        }
    }

    private var stateMenu: some View {
        menuField("State", value: draft.state, placeholder: "Choose a state") {
            Button("Not sure, or several states") { draft.state = "Not sure" }
            ForEach(Legal.states, id: \.self) { s in Button(s) { draft.state = s } }
        }
    }

    private var lawField: some View {
        VStack(alignment: .leading, spacing: 10) {
            menuField(bill ? "Law it amends or repeals (optional)" : "Law or rule challenged",
                      value: draft.lawType, placeholder: "Type of rule") {
                Button("None") { draft.lawType = "" }
                Button("Not sure") { draft.lawType = "Not sure" }
                ForEach(Legal.lawTypes.indices, id: \.self) { i in
                    Button {
                        draft.lawType = Legal.lawTypes[i].name
                    } label: {
                        Text(Legal.lawTypes[i].name)
                        Text(Legal.lawTypes[i].tip)
                    }
                }
                Button("Other") { draft.lawType = "Other" }
            }
            field(bill ? "Name or cite it (optional)" : "Name or cite it",
                  text: $draft.lawName, prompt: lawExample)
            let finders = Legal.finders(level: draft.level, type: draft.lawType)
            if !finders.isEmpty {
                HStack(spacing: 12) {
                    Text("Find the text:").foregroundStyle(Color.lokiMuted)
                    ForEach(finders.indices, id: \.self) { i in
                        if let url = URL(string: finders[i].url) {
                            Link("\(finders[i].name) ↗", destination: url)
                        }
                    }
                }
                .font(LokiFont.ui(13, relativeTo: .footnote))
            }
        }
    }

    private var lawExample: String {
        guard let type = Legal.lawType(draft.lawType) else { return "A plain description is fine" }
        if let ex = type.examples[draft.level], !ex.isEmpty { return "e.g. \(ex)" }
        if let ex = type.examples.values.first(where: { !$0.isEmpty }) { return "e.g. \(ex)" }
        return "A plain description is fine"
    }

    private var postAs: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Post as").font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiInk)
            Picker("Post as", selection: $draft.anonymous) {
                Text("My Loki number").tag(false)
                Text("Anonymous").tag(true)
            }
            .pickerStyle(.segmented)
            if draft.anonymous {
                Text("Readers see “Anonymous.” Moderators can still see who posted.")
                    .font(LokiFont.ui(13, relativeTo: .footnote))
                    .foregroundStyle(Color.lokiMuted)
            }
        }
    }

    private var privilegeNote: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "lock.shield").foregroundStyle(Color.lokiWarn).accessibilityHidden(true)
            Text("Everything you post is public. Never include privileged or confidential client information, or anyone's private details.")
                .font(LokiFont.ui(14))
                .foregroundStyle(Color.lokiInk)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.lokiWarn.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var submitArea: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 4) {
                Text("By posting, you agree to the")
                Button("community guidelines") { showGuidelines = true }
            }
            .font(LokiFont.ui(13, relativeTo: .footnote))
            .foregroundStyle(Color.lokiMuted)
            if let screenNote {
                ScreenNoteView(note: screenNote,
                               onEdit: { self.screenNote = nil },
                               onPostAnyway: {
                                   self.screenNote = nil
                                   postAnyway = true
                                   submit()
                               })
            }
            if bill && !draft.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    BillExportButton(make: { BillPDF.bill(from: draft) })
                        .font(LokiFont.uiBold(15))
                        .buttonStyle(.glass)
                    Text("Lays it out like a real bill, with numbered lines, ready to print or send. Made on this iPhone.")
                        .font(LokiFont.ui(12, relativeTo: .caption))
                        .foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            ErrorLine(text: error)
            PrimaryButton(title: editing == nil ? (bill ? "Publish bill" : "Publish argument") : "Save changes",
                          busy: busy, action: submit)
            if editing == nil && !draft.isEmpty {
                Button("Clear draft", role: .destructive) { confirmClear = true }
                    .font(LokiFont.ui(14))
                    .frame(maxWidth: .infinity)
                    .confirmationDialog("Clear this draft?", isPresented: $confirmClear, titleVisibility: .visible) {
                        Button("Clear draft", role: .destructive) { draft = PostDraft(); DraftStore.clear() }
                        Button("Cancel", role: .cancel) {}
                    }
            }
            if editing == nil {
                Text("Drafts save on this iPhone as you type. Nothing is posted until you publish.")
                    .font(LokiFont.ui(12, relativeTo: .caption))
                    .foregroundStyle(Color.lokiMuted)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
            }
        }
    }

    // MARK: Building blocks

    private func field(_ label: String, text: Binding<String>, prompt: String,
                       vertical: Bool = false, lines: ClosedRange<Int> = 1...1) -> some View {
        LokiField(label: label, text: text, prompt: prompt, axis: vertical ? .vertical : .horizontal,
                  lines: vertical ? lines : nil)
            .textInputAutocapitalization(.sentences)
    }

    private func menuField<Content: View>(_ label: String, value: String, placeholder: String,
                                          @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiInk)
            Menu {
                content()
            } label: {
                HStack {
                    Text(value.isEmpty ? placeholder : value)
                        .foregroundStyle(value.isEmpty ? Color.lokiMuted : Color.lokiInk)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.footnote)
                        .foregroundStyle(Color.lokiMuted)
                }
                .font(LokiFont.serif(17))
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .lokiGlass(RoundedRectangle(cornerRadius: 14, style: .continuous), interactive: true)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(label)
            .accessibilityValue(value.isEmpty ? placeholder : value)
        }
    }

    // MARK: Actions

    private func submit() {
        if let problem = draft.problem {
            error = problem
            return
        }
        if let original = library.copiedFrom(draft) {
            error = "This matches “\(original)” almost word for word. Put it in your own words, or vote on and mark up theirs instead."
            return
        }
        busy = true
        error = nil
        let skipCheck = postAnyway
        postAnyway = false
        Task {
            defer { busy = false }
            // The on-device conduct check, unless turned off. Advisory only: the author decides.
            if !skipCheck && model.settings.aiScreening,
               let note = await Theodore.screen([draft.title, draft.thesis, draft.body].joined(separator: "\n\n")) {
                screenNote = note
                return
            }
            do {
                if let editing {
                    try await library.update(editing.id, with: draft)
                    DraftStore.clearRevision(editing.id)
                    onDone(editing.id)
                } else {
                    let id = try await library.publish(draft)
                    DraftStore.clear()
                    draft = PostDraft()
                    onDone(id)
                }
            } catch {
                self.error = Friendly.message(error)
            }
        }
    }
}
