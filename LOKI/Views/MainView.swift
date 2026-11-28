import SwiftUI

/// The signed-in shell: masthead, the three places, and the footer.
struct MainView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum Place: Int, CaseIterable, Identifiable {
        case library, write, mine, review
        var id: Int { rawValue }
        var title: String {
            switch self {
            case .library: "Library"
            case .write: "Write"
            case .mine: "My work"
            case .review: "Review"
            }
        }
    }

    enum Sheet: String, Identifiable {
        case profile, privacy, about, guidelines
        var id: String { rawValue }
    }

    @State private var place: Place = .library
    @State private var forward = true
    @State private var sheet: Sheet?
    @State private var path: [UUID] = []
    @State private var library = Library()
    @State private var homeTaps = 0
    @Namespace private var pill

    var body: some View {
        NavigationStack(path: $path) {
            ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 22) {
                    header.id("top")
                    nav
                    content
                        .id(place)
                        .transition(reduceMotion ? .opacity : .push(from: forward ? .trailing : .leading))
                    footer
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .refreshable { await library.refresh() }
            .onChange(of: homeTaps) {
                withAnimation(reduceMotion ? nil : .smooth) { proxy.scrollTo("top", anchor: .top) }
            }
            }
            .background(Color.lokiBackground.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .keyboardDoneButton()
            .navigationDestination(for: UUID.self) { id in
                PostDetailView(id: id)
            }
        }
        .environment(library)
        .environment(\.goHome, goHome)
        .task { await library.refresh() }
        .sheet(item: $sheet) { s in
            switch s {
            case .profile: ProfileView().environment(library)
            case .privacy: InfoSheet(page: .privacy)
            case .about: InfoSheet(page: .about)
            case .guidelines: InfoSheet(page: .guidelines)
            }
        }
    }

    /// Back to the Library, at the top, from anywhere.
    private func goHome() {
        path.removeAll()
        show(.library)
        homeTaps += 1
    }

    private func show(_ p: Place) {
        guard p != place else { return }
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
                        .frame(width: 40, height: 40)
                        .background(Color.lokiSurface, in: Circle())
                        .overlay(Circle().stroke(Color.lokiLine, lineWidth: 1))
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Home")
                Spacer()
                Button { sheet = .profile } label: {
                    Seal(initial: model.profile?.initial ?? "?", size: 40)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Your profile")
            }
        }
        .padding(.top, 8)
    }

    // MARK: Navigation (Library on its own row, Write and My work beneath)

    private var nav: some View {
        GlassEffectContainer(spacing: 6) {
            VStack(spacing: 2) {
                navButton(.library)
                HStack(spacing: 4) {
                    navButton(.write)
                    navButton(.mine)
                    if model.isModerator { navButton(.review) }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .sensoryFeedback(.selection, trigger: place)
    }

    private func navButton(_ p: Place) -> some View {
        let selected = place == p
        return Button {
            show(p)
        } label: {
            // A snug pill around the word; the tap area stays a comfortable 44 points tall.
            Text(p.title.uppercased())
                .font(LokiFont.uiBold(14, relativeTo: .subheadline))
                .tracking(1.6)
                .foregroundStyle(selected ? Color.lokiInk : Color.lokiMuted)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background {
                    if selected {
                        Capsule()
                            .fill(.clear)
                            .glassEffect(.regular.interactive(), in: Capsule())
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
            LibraryView()
        case .write:
            WriteView { id in
                show(.library)
                path.append(id)
            }
        case .mine:
            MyWorkView { show(.write) }
        case .review:
            ReviewView { id in path.append(id) }
        }
    }

    // MARK: Footer

    private var footer: some View {
        VStack(spacing: 12) {
            Divider().overlay(Color.lokiLine)
            HStack(spacing: 22) {
                Button("About") { sheet = .about }
                Button("Privacy & AI") { sheet = .privacy }
                Button("Guidelines") { sheet = .guidelines }
            }
            .font(LokiFont.ui(14))
            .frame(minHeight: 44)
            Text("Alpha 1 · for testing only")
                .font(LokiFont.ui(12, relativeTo: .caption))
                .foregroundStyle(Color.lokiMuted)
        }
        .padding(.top, 12)
    }
}
