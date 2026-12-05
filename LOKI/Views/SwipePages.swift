import SwiftUI
import UIKit

/// The Library's three pages. Swipe right for For you, left for Saved. Home sits in the middle.
enum LibraryPage: Int, CaseIterable, Identifiable {
    case forYou, home, saved
    var id: Int { rawValue }
    var title: String {
        switch self {
        case .forYou: "For you"
        case .home: "Home"
        case .saved: "Saved"
        }
    }
}

/// Under LOKI: "For you" and "Saved", the Library's side pages, in the order you swipe to them
/// (For you to the left of Home, Saved to the right). The one you're on is green;
/// tap it again to go back to Home.
struct PageDots: View {
    @Binding var page: LibraryPage
    /// False on other tabs: neither is marked.
    var active = true
    var select: (LibraryPage) -> Void

    var body: some View {
        HStack(spacing: 6) {
            link(.forYou, symbol: "sparkles")
            Circle().fill(Color.lokiMuted.opacity(0.4)).frame(width: 3, height: 3).accessibilityHidden(true)
            link(.saved, symbol: "star")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Library pages")
    }

    private func link(_ p: LibraryPage, symbol: String) -> some View {
        let on = active && page == p
        return Button { select(on ? .home : p) } label: {
            Label(p.title, systemImage: symbol)
                .font(LokiFont.ui(12, relativeTo: .caption))
                .foregroundStyle(on ? Color.lokiGreen : Color.lokiMuted)
                .padding(.horizontal, 10)
                .frame(minHeight: 28)
                .background {
                    if on {
                        Capsule().fill(Color.lokiGreen.opacity(0.12))
                            .overlay(Capsule().stroke(Color.lokiGreen.opacity(0.45), lineWidth: 1))
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityHint(on ? "Goes back to Home" : "")
    }
}

/// Posts you starred. Kept only on this iPhone, encrypted, and erased when you sign out.
@MainActor
@Observable
final class Saved {
    static let shared = Saved()
    private static let key = "loki.saved"
    private(set) var ids: [UUID]

    private init() { ids = Vault.load([UUID].self, Self.key) ?? [] }

    func contains(_ id: UUID) -> Bool { ids.contains(id) }

    func toggle(_ id: UUID) {
        if let i = ids.firstIndex(of: id) { ids.remove(at: i) } else { ids.insert(id, at: 0) }
        Vault.save(ids, Self.key)
    }

    func clear() { ids = [] }
}

/// The star on a post.
struct SaveButton: View {
    let id: UUID
    private var saved: Saved { Saved.shared }

    var body: some View {
        let on = saved.contains(id)
        Button { saved.toggle(id) } label: {
            ToolbarIcon(symbol: on ? "star.fill" : "star", tint: on ? .lokiAccent : .lokiInk)
        }
        .sensoryFeedback(.selection, trigger: on)
        .accessibilityLabel(on ? "Saved. Tap to remove." : "Save")
    }
}

/// Left page: a few picks from your interests. New ones each day, or shuffle anytime.
struct ForYouView: View {
    @Environment(Library.self) private var library
    @Environment(AppModel.self) private var model
    @State private var shuffles = 0

    private static let count = 6

    private var interests: [String] { model.profile?.interests ?? [] }

    private var picks: [Post] {
        let pool = library.posts
            .filter { !$0.isMine && !$0.hidden && !$0.unpublished && (interests.isEmpty || Legal.matches(interests, category: $0.category)) }
            .sorted { $0.id.uuidString < $1.id.uuidString }
        let day = Int(Date().timeIntervalSince1970 / 86_400)
        var rng = SeededRandom(seed: UInt64(day) &* 1_000_003 &+ UInt64(shuffles))
        return Array(pool.shuffled(using: &rng).prefix(Self.count))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PageHeading(title: "For you",
                        note: interests.isEmpty
                            ? "Picked at random. Add interests in Settings, Profile to see more of what you like."
                            : "Picked from your interests. New picks every day.",
                        symbol: "sparkles") {
                Button { shuffles += 1 } label: {
                    Image(systemName: "shuffle")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Color.lokiInk)
                        .frame(width: 36, height: 36)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Shuffle")
            }
            let list = picks
            if list.isEmpty {
                Text("Nothing here yet. Check back soon.")
                    .font(LokiFont.serif(16)).foregroundStyle(Color.lokiMuted)
                    .padding(.vertical, 30).frame(maxWidth: .infinity)
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(list) { post in
                        NavigationLink(value: post.id) { PostCard(post: post) }.buttonStyle(.plain)
                    }
                }
            }
        }
        .animation(.smooth, value: shuffles)
    }
}

/// Right page: posts you starred.
struct SavedView: View {
    @Environment(Library.self) private var library
    private var saved: Saved { Saved.shared }
    @State private var query = ""

    var body: some View {
        let all = saved.ids.compactMap { library.post($0) }
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        let list = q.isEmpty ? all : all.filter { p in
            [p.title, p.thesis, p.category, p.lawName, p.byline].contains { $0.lowercased().contains(q) }
        }
        VStack(alignment: .leading, spacing: 14) {
            PageSearch(text: $query, prompt: "Search saved",
                       note: "Saved · only on this iPhone. Nobody else sees your list.")
            if !all.isEmpty && list.isEmpty {
                Text("Nothing you saved matches that.")
                    .font(LokiFont.serif(16)).foregroundStyle(Color.lokiMuted)
                    .padding(.vertical, 30).frame(maxWidth: .infinity)
            } else if list.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "star").font(.system(size: 28)).foregroundStyle(Color.lokiBrass)
                    Text("Tap the star on any post to keep it here.")
                        .font(LokiFont.serif(16)).foregroundStyle(Color.lokiMuted)
                        .multilineTextAlignment(.center)
                }
                .padding(.vertical, 30).frame(maxWidth: .infinity)
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(list) { post in
                        NavigationLink(value: post.id) { PostCard(post: post) }.buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

/// A repeatable shuffle, so the day's picks stay the same until you tap Shuffle.
struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Argue against it: private practice. Write your case the other way and, if you like,
/// ask Theodore how you did. Nothing is posted or saved.
struct ArguePracticeSheet: View {
    let post: Post
    @Environment(\.dismiss) private var dismiss
    @State private var answer = ""
    @State private var feedback: String?
    @State private var working = false
    @State private var error: String?
    @State private var confirmClose = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Label("Private practice", systemImage: "lock")
                        .font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiAccent)
                    Text("Make the best case against this. Only you see it. Nothing is posted or saved.")
                        .font(LokiFont.ui(14)).foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(post.title).font(LokiFont.serifBold(18)).foregroundStyle(Color.lokiInk)
                        if !post.thesis.isEmpty {
                            Text(post.thesis).font(LokiFont.serif(15)).foregroundStyle(Color.lokiInk.opacity(0.85))
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .lokiSurface()

                    LokiField(label: "Your case against it", text: $answer,
                              prompt: "Make the strongest argument the other way", axis: .vertical, lines: 6...18)

                    if Theodore.isReady {
                        Button { judge() } label: {
                            Label("How did I do?", systemImage: "sparkles")
                                .font(LokiFont.uiBold(15)).frame(maxWidth: .infinity, minHeight: 34)
                        }
                        .lokiAction()
                        .disabled(answer.trimmingCharacters(in: .whitespacesAndNewlines).count < 20 || working)
                        Text("Optional. Theodore reads it on this iPhone.")
                            .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                    }
                    if working {
                        HStack(spacing: 8) {
                            Mascot(who: .theodore, size: 26, busy: true)
                            Text("Theodore is reading your answer…").font(LokiFont.ui(13)).foregroundStyle(Color.lokiMuted)
                        }
                    }
                    ErrorLine(text: error)
                    if let feedback {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Label { Text("Theodore's take") } icon: { Mascot(who: .theodore, size: 22) }.font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiBrass)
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
                .padding(20)
            }
            .lokiBackdrop()
            .scrollDismissesKeyboard(.interactively)
            .keyboardDoneButton()
            .navigationTitle("Argue against it")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { answer.isEmpty ? dismiss() : (confirmClose = true) }
                }
            }
            .confirmationDialog("Close? Your answer isn't saved.", isPresented: $confirmClose, titleVisibility: .visible) {
                Button("Close", role: .destructive) { dismiss() }
                Button("Keep writing", role: .cancel) {}
            }
        }
        .interactiveDismissDisabled(!answer.isEmpty)
    }

    private func judge() {
        working = true
        error = nil
        Task {
            do {
                feedback = try await Theodore.judgeRebuttal(title: post.title, text: post.body, rebuttal: answer)
            } catch {
                self.error = Theodore.friendly(error)
            }
            working = false
        }
    }
}

/// Shown once over the Library: quiet floating tips about swiping. Tap anywhere or Got it to close.
struct SwipeTips: View {
    var dismiss: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var nudge = false

    var body: some View {
        ZStack {
            Rectangle().fill(Color.lokiBackground.opacity(0.55))
                .ignoresSafeArea()
                .onTapGesture(perform: dismiss)
            VStack(spacing: 0) {
                tip(symbol: "circle.grid.3x3", text: "Tap a dot under LOKI to jump between pages", arrow: "arrow.up")
                    .padding(.top, 96)
                Spacer()
                HStack(alignment: .center) {
                    side(arrow: "chevron.left.2", title: "For you", note: "Swipe right", leading: true)
                    Spacer()
                    side(arrow: "chevron.right.2", title: "Saved", note: "Swipe left", leading: false)
                }
                .padding(.horizontal, 18)
                Text("Works from anywhere on the Library, even on a card. On Trends or My work, swipe right to come back here.")
                    .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                    .multilineTextAlignment(.center)
                    .padding(.top, 14).padding(.horizontal, 40)
                Spacer()
                Button(action: dismiss) {
                    Text("Got it").font(LokiFont.uiBold(15)).padding(.horizontal, 28).frame(minHeight: 40)
                }
                .buttonStyle(.glass)
                .padding(.bottom, 40)
            }
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { nudge = true }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape, dismiss)
    }

    private func tip(symbol: String, text: String, arrow: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: arrow).font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.lokiAccent)
                .offset(y: nudge ? -4 : 0)
                .accessibilityHidden(true)
            Text(text).font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiInk)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .lokiGlass(Capsule())
        }
    }

    private func side(arrow: String, title: String, note: String, leading: Bool) -> some View {
        VStack(alignment: leading ? .leading : .trailing, spacing: 6) {
            Image(systemName: arrow).font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Color.lokiAccent)
                .offset(x: nudge ? (leading ? -6 : 6) : 0)
                .accessibilityHidden(true)
            Text(title).font(LokiFont.serifBold(20)).foregroundStyle(Color.lokiInk)
            Text(note).font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
        }
        .padding(14)
        .lokiGlass(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(note) for \(title)")
    }
}

/// A sideways swipe that works anywhere, even starting on a card or button. Once the finger is
/// clearly moving sideways, the tap underneath is cancelled, so a swipe never opens a post.
/// Up and down still scroll as usual.
struct SideSwipe: UIGestureRecognizerRepresentable {
    var enabled: Bool
    var began: () -> Void
    var ended: (_ dx: CGFloat, _ dy: CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        pan.cancelsTouchesInView = true
        pan.isEnabled = enabled
        return pan
    }

    func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
        recognizer.isEnabled = enabled
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began:
            began()
        case .ended, .cancelled, .failed:
            let t = recognizer.translation(in: recognizer.view)
            ended(recognizer.state == .ended ? t.x : 0, t.y)
        default:
            break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        /// Only starts for a mostly sideways movement.
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let pan = g as? UIPanGestureRecognizer else { return false }
            let v = pan.velocity(in: pan.view)
            return abs(v.x) > abs(v.y) * 1.3
        }

        func gestureRecognizer(_ g: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }
}

/// A toolbar icon in the same size and color as the round buttons on the main screen,
/// so Home, Save and Share look the same everywhere and follow the theme.
struct ToolbarIcon: View {
    let symbol: String
    var tint: Color = .lokiInk

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(tint)
    }
}
