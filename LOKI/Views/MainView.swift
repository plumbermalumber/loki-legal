import SwiftUI
import UIKit
import Combine

/// The signed-in shell: masthead, the three places, and the footer.
struct MainView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum Place: Int, CaseIterable, Identifiable {
        case library, write, mine, trends, review
        var id: Int { rawValue }
        var title: String {
            switch self {
            case .library: "Library"
            case .write: "Write"
            case .mine: "My work"
            case .trends: "Trends"
            case .review: "Moderate"
            }
        }
    }

    enum Sheet: String, Identifiable {
        case profile, privacy, about, guidelines, inbox, contact, labels, challenge, citeCheck
        var id: String { rawValue }
    }

    @State private var place: Place = .library
    @State private var forward = true
    @State private var sheet: Sheet?
    @State private var path: [UUID] = []
    @State private var library = Library()
    @State private var inbox = Inbox()
    @State private var router = Router.shared
    @State private var homeTaps = 0
    /// Bumped when a new draft is started from elsewhere, so Write reloads it.
    @State private var writeGeneration = 0
    @State private var pendingDraft: Idea?
    @State private var pendingChallenge: PostDraft?
    @State private var community = Community()
    @State private var page: LibraryPage = .home
    /// True during a sideways swipe, so lifting a finger on a card turns the page instead of opening the card.
    @State private var swiping = false
    @Namespace private var pill
    /// Settings, Display: show or hide the Trends tab.
    @AppStorage("loki.showTrends") private var showTrends = true
    /// Settings, Moderate: when on, moderators see Moderate in place of Trends.
    @AppStorage("loki.moderatorMode") private var moderatorMode = true
    /// The one-time swipe tips over the Library.
    @AppStorage("loki.swipeTipsSeen") private var swipeTipsSeen = false

    var body: some View {
        NavigationStack(path: Binding(get: { path }, set: { new in
            if swiping && new.count > path.count { return }
            path = new
        })) {
            ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 22) {
                    header.id("top")
                    nav
                    content
                        .id("\(place.rawValue)-\(page.rawValue)-\(writeGeneration)")
                        .transition(reduceMotion ? .opacity : .push(from: forward ? .trailing : .leading))
                    footer
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 28)
                // Swipe anywhere, even starting on a card or button, to turn the page.
                .contentShape(Rectangle())
                .gesture(SideSwipe(enabled: place != .write,
                                   began: { swiping = true },
                                   ended: finishSwipe))
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .backToTop()
            .refreshable { await library.refresh() }
            .overlay {
                if place == .library && !swipeTipsSeen {
                    SwipeTips { withAnimation(.smooth(duration: 0.3)) { swipeTipsSeen = true } }
                        .transition(.opacity)
                }
            }
            .onChange(of: homeTaps) {
                withAnimation(reduceMotion ? nil : .smooth) { proxy.scrollTo("top", anchor: .top) }
            }
            }
            .lokiBackdrop()
            .toolbar(.hidden, for: .navigationBar)
            .keyboardDoneButton()
            .navigationDestination(for: UUID.self) { id in
                PostDetailView(id: id)
            }
        }
        .environment(library)
        .environment(inbox)
        .environment(community)
        .environment(\.goHome, goHome)
        .environment(\.startChallenge, startChallenge)
        .task {
            await library.refresh()
            await inbox.load()
            await library.checkVoter()
            await Push.requestPermission()
            Push.scheduleDaily(model.dailyReminder)
            handleRouter()
            // Trends opens instantly if it's ready ahead of time.
            if showTrends, let t = try? await Trends.load() { TrendsCache.last = t }
        }
        .confirmationDialog("Replace your draft in progress?", isPresented: Binding(
            get: { pendingDraft != nil }, set: { if !$0 { pendingDraft = nil } }), titleVisibility: .visible) {
            Button("Replace it", role: .destructive) {
                if let idea = pendingDraft { DraftStore.save(idea.asDraft()) }
                pendingDraft = nil
                show(.write)
            }
            Button("Keep my draft", role: .cancel) { pendingDraft = nil }
        } message: {
            Text("You're already writing something. Replacing it can't be undone.")
        }
        .confirmationDialog("Replace your draft in progress?", isPresented: Binding(
            get: { pendingChallenge != nil }, set: { if !$0 { pendingChallenge = nil } }), titleVisibility: .visible) {
            Button("Replace it", role: .destructive) {
                if let d = pendingChallenge { beginWriting(d) }
                pendingChallenge = nil
            }
            Button("Keep my draft", role: .cancel) { pendingChallenge = nil }
        } message: {
            Text("You're already writing something. Starting a challenge replaces it, and that can't be undone.")
        }
        .onChange(of: router.openPost) { handleRouter() }
        .onChange(of: router.openInbox) { handleRouter() }
        .onChange(of: router.showArgumentOfTheDay) { handleRouter() }
        .onChange(of: router.openWrite) { handleRouter() }
        .onChange(of: router.openIdeas) { handleRouter() }
        .onChange(of: router.showLabels) {
            if router.showLabels {
                router.showLabels = false
                sheet = .labels
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
            library.newSoundPick = true   // a new Most sound this week pick each time you come back, swapped in place
            Task {
                await library.refresh()
                await inbox.load()
            }
        }
        .sheet(item: $sheet, onDismiss: { Task { await inbox.load() } }) { s in
            switch s {
            case .profile:
                ProfileView(onOpenPost: { id in
                    sheet = nil
                    path.removeAll()
                    path.append(id)
                })
                .environment(library).environment(community)
            case .privacy: InfoSheet(page: .privacy)
            case .about: InfoSheet(page: .about)
            case .guidelines: InfoSheet(page: .guidelines)
            case .contact: ContactView().environment(library)
            case .labels: InfoSheet(page: .labels)
            case .citeCheck:
                CiteCheckSheet()
            case .challenge:
                ChallengeSheet(onOpen: { id in path.removeAll(); path.append(id) },
                               onArgue: startChallenge)
                    .environment(library)
            case .inbox:
                InboxView { id in
                    path.removeAll()
                    path.append(id)
                }
                .environment(inbox)
                .environment(community)
            }
        }
    }

    /// Follows a tapped notification or a shared link.
    private func handleRouter() {
        if let id = router.openPost {
            router.openPost = nil
            sheet = nil
            path.removeAll()
            path.append(id)
        }
        if router.openInbox {
            router.openInbox = false
            sheet = .inbox
        }
        if router.openWrite {
            router.openWrite = false
            sheet = nil
            path.removeAll()
            show(.write)
        }
        if router.openIdeas {
            router.openIdeas = false
            sheet = nil
            path.removeAll()
            show(.mine)
        }
        if router.showArgumentOfTheDay {
            router.showArgumentOfTheDay = false
            sheet = nil
            goHome()
            if let id = library.argumentOfTheDay { path.append(id) }
        }
    }

    /// Write an argument against a post (Challenge me). Asks before replacing a draft.
    private func startChallenge(_ post: Post) {
        let d = PostDraft.challenging(post)
        sheet = nil
        if DraftStore.load().isEmpty { beginWriting(d) } else { pendingChallenge = d }
    }

    private func beginWriting(_ d: PostDraft) {
        DraftStore.save(d)
        writeGeneration += 1
        path.removeAll()
        show(.write)
        homeTaps += 1
    }

    /// Back to the Library, at the top, from anywhere.
    private func goHome() {
        guard !swiping else { return }
        path.removeAll()
        show(.library)
        turn(to: .home)
        homeTaps += 1
    }

    /// Library: swipe right for For you, left for Saved. On Trends, My work or Moderate,
    /// swipe right to go back to the Library. (Write has no swipe, so selecting text works.)
    private func finishSwipe(dx: CGFloat, dy: CGFloat) {
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            swiping = false
        }
        guard abs(dx) > 60, abs(dx) > abs(dy) * 1.5 else { return }
        if place == .library {
            let next = page.rawValue + (dx < 0 ? 1 : -1)
            if let p = LibraryPage(rawValue: next) { turn(to: p) }
        } else if place != .write, dx > 0, path.isEmpty {
            forward = false
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.38)) {
                place = .library
                page = .home
            }
        }
    }

    private func turn(to p: LibraryPage) {
        guard p != page else { return }
        forward = p.rawValue > page.rawValue
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.38)) { page = p }
    }

    /// Opens a sheet from a button, unless the finger was swiping.
    private func open(_ s: Sheet) {
        guard !swiping else { return }
        sheet = s
    }

    private func show(_ p: Place) {
        guard p != place, !swiping else { return }
        forward = p.rawValue > place.rawValue
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.38)) { place = p }
    }

    // MARK: Header

    private var header: some View {
        ZStack {
            Button(action: goHome) { Masthead(compact: true) }
                .buttonStyle(.plain)
                .accessibilityHint("Goes to the Library")
            HStack {
                Button(action: goHome) {
                    Image(systemName: "house")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(Color.lokiInk)
                        .frame(width: 44, height: 44)
                        .lokiGlass(Circle(), interactive: true)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Home")
                // Zelda's Cite check: is a citation written right, and is it real?
                Button { open(.citeCheck) } label: {
                    Image(systemName: "text.viewfinder")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(Color.lokiInk)
                        .frame(width: 44, height: 44)
                        .lokiGlass(Circle(), interactive: true)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cite check with Zelda")
                .accessibilityHint("Scan or type a citation to check it's written right and real")
                Spacer()
                Button { open(.inbox) } label: {
                    Image(systemName: inbox.badge > 0 ? "bell.badge" : "bell")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(inbox.badge > 0 ? Color.lokiAccent : Color.lokiInk)
                        .frame(width: 44, height: 44)
                        .lokiGlass(Circle(), interactive: true)
                        .overlay(alignment: .topTrailing) {
                            if inbox.badge > 0 {
                                Text("\(min(inbox.badge, 99))")
                                    .font(LokiFont.uiBold(11, relativeTo: .caption2))
                                    .foregroundStyle(Color.lokiAccentInk)
                                    .padding(.horizontal, 5)
                                    .frame(minWidth: 18, minHeight: 18)
                                    .background(Color.lokiAccent, in: Capsule())
                                    .offset(x: 4, y: -4)
                            }
                        }
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(inbox.badge > 0 ? "Inbox, \(inbox.badge) new" : "Inbox")
                Button { open(.profile) } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(Color.lokiInk)
                        .frame(width: 44, height: 44)
                        .lokiGlass(Circle(), interactive: true)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Settings")
            }
        }
        .padding(.top, 8)
    }

    // MARK: Navigation (Library on its own row, Write and My work beneath)

    private var nav: some View {
        GlassEffectContainer(spacing: 6) {
            VStack(spacing: 2) {
                // For you and Saved sit beside LIBRARY, lined up with the columns below.
                HStack(spacing: 0) {
                    PageLink(target: .forYou, page: page, active: place == .library, select: pageTap)
                        .frame(maxWidth: .infinity)
                    navButton(.library).frame(maxWidth: .infinity)
                    PageLink(target: .saved, page: page, active: place == .library, select: pageTap)
                        .frame(maxWidth: .infinity)
                }
                .sensoryFeedback(.selection, trigger: page)
                // Equal columns, so My work sits right under Library and everything stays centered.
                HStack(spacing: 0) {
                    navButton(.write).frame(maxWidth: .infinity)
                    navButton(.mine).frame(maxWidth: .infinity)
                    if let third { navButton(third).frame(maxWidth: .infinity) }
                }
                .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity)
        .onChange(of: third) {
            // If the tab you're on goes away (turned off in Settings), go back to the Library.
            if (place == .trends || place == .review) && place != third { place = .library }
        }
        .sensoryFeedback(.selection, trigger: place)
    }

    /// For you or Saved: from another tab, back to the Library on that page.
    private func pageTap(_ p: LibraryPage) {
        guard !swiping else { return }
        if place != .library {
            path.removeAll()
            show(.library)
            page = p
        } else {
            turn(to: p)
        }
    }

    /// The third item under Library: Moderate for moderators in moderator mode,
    /// otherwise Trends unless it's turned off.
    private var third: Place? {
        if model.isModerator && moderatorMode { return .review }
        return showTrends ? .trends : nil
    }

    private func navButton(_ p: Place) -> some View {
        let selected = place == p
        return Button {
            // Library always goes back to its home page, from anywhere.
            if p == .library { goHome() } else { show(p) }
        } label: {
            // A snug pill around the word; the tap area stays a comfortable 44 points tall.
            Text(p.title.uppercased())
                .font(LokiFont.uiBold(selected ? 15 : 14, relativeTo: .subheadline))
                .tracking(1.6)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(selected ? Color.lokiGreen : Color.lokiMuted)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background {
                    if selected {
                        // The green of the rule under LOKI, kept light: a soft wash and a thin edge.
                        Capsule()
                            .fill(Color.lokiGreen.opacity(0.14))
                            .overlay(Capsule().stroke(Color.lokiGreen.opacity(0.55), lineWidth: 1))
                            .matchedGeometryEffect(id: "pill", in: pill)
                    }
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: Content

    @ViewBuilder
    private var content: some View {
        switch place {
        case .library:
            switch page {
            case .forYou: ForYouView()
            case .saved: SavedView()
            case .home:
                LibraryView(resetToken: homeTaps,
                            onOpen: { id in if !swiping { path.append(id) } },
                            onChallengeMe: { open(.challenge) })
            }
        case .write:
            WriteView { id in
                show(.library)
                path.append(id)
            }
        case .trends:
            TrendsView { id in if !swiping { path.append(id) } }
        case .review:
            ReviewView { id in if !swiping { path.append(id) } }
        case .mine:
            MyWorkView(onKeepWriting: { show(.write) },
                       onStartDraft: { idea in
                           let current = DraftStore.load()
                           if idea.isDraft {
                               // A full draft from an AI app: ask before replacing work in progress.
                               if current.isEmpty {
                                   DraftStore.save(idea.asDraft())
                                   show(.write)
                               } else {
                                   pendingDraft = idea
                               }
                           } else {
                               var draft = current
                               draft.body += (draft.body.isEmpty ? "" : "\n\n") + idea.body
                               DraftStore.save(draft)
                               show(.write)
                           }
                       })
        }
    }

    // MARK: Footer

    private var footer: some View {
        VStack(spacing: 8) {
            Divider().overlay(Color.lokiLine)
            HStack(spacing: 22) {
                Button("About") { open(.about) }
                Button("Privacy & AI") { open(.privacy) }
                Button("Guidelines") { open(.guidelines) }
                Button("Contact") { open(.contact) }
            }
            .font(LokiFont.ui(14))
            .frame(minHeight: 44)
            PersuasionNote()
            Text("Alpha 1 · for testing only")
                .font(LokiFont.ui(12, relativeTo: .caption))
                .foregroundStyle(Color.lokiMuted)
        }
        // Sits close to the page above it (the stack adds 22 points on its own).
        .padding(.top, -10)
    }
}
