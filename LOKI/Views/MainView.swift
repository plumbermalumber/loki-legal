import SwiftUI

/// The signed-in shell: masthead, the three places, and the footer.
struct MainView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum Place: Int, CaseIterable, Identifiable {
        case library, write, mine
        var id: Int { rawValue }
        var title: String {
            switch self {
            case .library: "Library"
            case .write: "Write"
            case .mine: "My work"
            }
        }
    }

    enum Sheet: String, Identifiable {
        case profile, privacy, about
        var id: String { rawValue }
    }

    @State private var place: Place = .library
    @State private var forward = true
    @State private var sheet: Sheet?
    @Namespace private var pill

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                header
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
        .sheet(item: $sheet) { s in
            switch s {
            case .profile: ProfileView()
            case .privacy: InfoSheet(page: .privacy)
            case .about: InfoSheet(page: .about)
            }
        }
    }

    // MARK: Header

    private var header: some View {
        ZStack {
            Masthead(compact: true)
            HStack {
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
        GlassEffectContainer(spacing: 10) {
            VStack(spacing: 10) {
                navButton(.library)
                    .frame(maxWidth: 220)
                HStack(spacing: 10) {
                    navButton(.write)
                    navButton(.mine)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .sensoryFeedback(.selection, trigger: place)
    }

    private func navButton(_ p: Place) -> some View {
        let selected = place == p
        return Button {
            guard p != place else { return }
            forward = p.rawValue > place.rawValue
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.38)) { place = p }
        } label: {
            Text(p.title.uppercased())
                .font(LokiFont.uiBold(14, relativeTo: .subheadline))
                .tracking(1.6)
                .foregroundStyle(selected ? Color.lokiInk : Color.lokiMuted)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background {
                    if selected {
                        Capsule()
                            .fill(.clear)
                            .glassEffect(.regular.interactive(), in: Capsule())
                            .matchedGeometryEffect(id: "pill", in: pill)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: Content (filled in by later milestones)

    @ViewBuilder
    private var content: some View {
        switch place {
        case .library:
            Placeholder(
                label: "The library",
                text: "Arguments and bills will live here. Search, filter, sort and vote arrive in milestone 2.",
                symbol: "books.vertical")
        case .write:
            Placeholder(
                label: "Write",
                text: "Draft an argument or a single-subject bill, with Theodore or entirely on your own. Arrives in milestone 2; Theodore joins in milestone 4.",
                symbol: "pencil.and.scribble")
        case .mine:
            Placeholder(
                label: "My work",
                text: "Your posts and the edits others propose to them will gather here.",
                symbol: "tray.full")
        }
    }

    // MARK: Footer

    private var footer: some View {
        VStack(spacing: 12) {
            Divider().overlay(Color.lokiLine)
            HStack(spacing: 22) {
                Button("About") { sheet = .about }
                Button("Privacy & AI") { sheet = .privacy }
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

private struct Placeholder: View {
    let label: String
    let text: String
    let symbol: String

    var body: some View {
        Card {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: symbol)
                    .foregroundStyle(Color.lokiBrass)
                    .accessibilityHidden(true)
                SectionLabel(text: label)
            }
            Text(text)
                .font(LokiFont.serif(17))
                .foregroundStyle(Color.lokiInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
