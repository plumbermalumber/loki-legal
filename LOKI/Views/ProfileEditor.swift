import SwiftUI
import Supabase

/// Loki number, role and interests. Used for first-time setup and for editing.
struct ProfileEditor: View {
    @Binding var draft: Profile
    @AppStorage(LibraryView.interestsKey) private var searchWithInterests = true

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Your name on LOKI").font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiInk)
                Text(draft.penName.isEmpty ? "Loki …" : draft.penName)
                    .font(LokiFont.serifBold(20)).foregroundStyle(Color.lokiInk)
                Text("Everyone here is a Loki with a number. No names, no titles: arguments win on their merits. Need credit for your work? Every post comes with a Certificate of Authorship only you hold.")
                    .font(LokiFont.ui(13, relativeTo: .footnote))
                    .foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Role").font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiInk)
                Picker("Role", selection: $draft.role) {
                    ForEach(Profile.roles, id: \.self) { Text($0).tag($0) }
                }
                .pickerStyle(.menu)
                .font(LokiFont.serif(17))
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                Text(Profile.roleDisclaimer)
                    .font(LokiFont.ui(13, relativeTo: .footnote))
                    .foregroundStyle(Color.lokiMuted)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Interests").font(LokiFont.uiBold(16)).foregroundStyle(Color.lokiInk)
                InterestPicker(selected: $draft.interests)
                Toggle(isOn: $searchWithInterests) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Search my interests first").font(LokiFont.ui(14)).foregroundStyle(Color.lokiInk)
                        Text("Searches start with these topics chosen. You can always clear them.")
                            .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
                    }
                }
            }
        }
    }

    /// Names are assigned by LOKI's server, so there's nothing to check here anymore.
    static func problem(with p: Profile) -> String? { nil }
}

/// Tappable chips that wrap onto new lines.
struct FlowChips: View {
    let options: [String]
    @Binding var selected: [String]
    var large = false

    var body: some View {
        WrapLayout(spacing: 8) {
            ForEach(options, id: \.self) { option in
                let on = selected.contains(option)
                Button {
                    if on { selected.removeAll { $0 == option } } else { selected.append(option) }
                } label: {
                    Text(option)
                        .font(LokiFont.ui(large ? 17 : 14))
                        .padding(.horizontal, large ? 18 : 12)
                        .padding(.vertical, large ? 11 : 8)
                        .frame(minHeight: large ? 46 : 36)
                        .foregroundStyle(on ? Color.lokiAccentInk : Color.lokiInk)
                        .lokiChip(selected: on)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                .sensoryFeedback(.selection, trigger: on)
            }
        }
    }
}

/// Interests: a whole area of law, or specific topics inside it. These shape For you, Trends,
/// Challenge me and search. Anyone can see them on your profile.
struct InterestPicker: View {
    @Binding var selected: [String]
    /// Profile shows "3 of 40 chosen"; Challenge me doesn't need it.
    var showCount = true
    @State private var open: Set<String> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if showCount {
                Text("Pick whole areas, or open one to choose specific topics. \(selected.count) of \(Profile.interestLimit) chosen.")
                    .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Legal.groups, id: \.name) { g in
                area(g.name)
            }
        }
        // Interests saved under an older area name move to the areas that replaced it.
        .onAppear {
            let now = Legal.current(selected)
            if now != selected { selected = now }
        }
    }

    private func area(_ name: String) -> some View {
        let whole = selected.contains(name)
        let topics = Legal.interestTopics(in: name)
        let picked = topics.filter(selected.contains).count
        let expanded = open.contains(name)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Button { toggle(name) } label: {
                    Label(name, systemImage: whole ? "checkmark.circle.fill" : "circle")
                        .font(LokiFont.uiBold(16))
                        .foregroundStyle(whole ? Color.lokiAccent : Color.lokiInk)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(name), all topics")
                .accessibilityAddTraits(whole ? .isSelected : [])
                Spacer()
                Button {
                    withAnimation(.smooth(duration: 0.25)) {
                        if expanded { open.remove(name) } else { open.insert(name) }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(picked > 0 ? "\(picked) topics" : "Topics")
                        Image(systemName: "chevron.down").rotationEffect(.degrees(expanded ? 180 : 0))
                    }
                    .font(LokiFont.ui(13, relativeTo: .footnote)).foregroundStyle(Color.lokiMuted)
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(expanded ? "Hide \(name) topics" : "Show \(name) topics")
            }
            if expanded {
                WrapLayout(spacing: 8) {
                    ForEach(topics, id: \.self) { t in
                        let on = selected.contains(t)
                        Button { toggle(t) } label: {
                            Text(t)
                                .font(LokiFont.ui(14))
                                .padding(.horizontal, 12).padding(.vertical, 8)
                                .frame(minHeight: 36)
                                .foregroundStyle(on ? Color.lokiAccentInk : Color.lokiInk)
                                .lokiChip(selected: on)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                        .sensoryFeedback(.selection, trigger: on)
                    }
                }
                .padding(.bottom, 6)
                .transition(.opacity)
            }
            if name != Legal.groups.last?.name { Divider().overlay(Color.lokiLine) }
        }
    }

    private func toggle(_ item: String) {
        if let i = selected.firstIndex(of: item) {
            selected.remove(at: i)
        } else if selected.count < Profile.interestLimit {
            selected.append(item)
        }
    }
}

/// Minimal flow layout: places children left to right and wraps.
struct WrapLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width {
                x = 0; y += rowHeight + spacing; rowHeight = 0
            }
            x += size.width + spacing
            maxX = max(maxX, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: min(maxX, width), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX; y += rowHeight + spacing; rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

/// First-time setup after the first sign-in.
struct ProfileSetupView: View {
    @Environment(AppModel.self) private var model
    @State private var draft = Profile(id: UUID(), penName: "", role: "Interested citizen", bio: "", bioAI: false, interests: [])
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
        ScrollView {
            VStack(spacing: 24) {
                Masthead(compact: true).padding(.top, 24)
                Card {
                    SectionLabel(text: "Welcome. Set up your profile")
                    Text("This is all we ask. No photo, phone number or location.")
                        .font(LokiFont.serif(16))
                        .foregroundStyle(Color.lokiInk)
                    ProfileEditor(draft: $draft)
                    ErrorLine(text: error)
                    PrimaryButton(title: "Continue", busy: busy, action: save)
                }
                Button("Sign out") { Task { await model.signOut() } }
                    .font(LokiFont.ui(14))
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .scrollDismissesKeyboard(.interactively)
        .lokiBackdrop()
        .toolbar(.hidden, for: .navigationBar)
        .keyboardDoneButton()
        }
        .task {
            // Show the member their Loki number. The server assigns the final one.
            if draft.penName.isEmpty, let handle: String = try? await supabase.rpc("suggest_handle").execute().value {
                draft.penName = handle
            }
        }
    }

    private func save() {
        guard let id = model.userID else { return }
        draft.id = id
        if draft.penName.isEmpty { draft.penName = "Loki" }   // the server gives the real number
        if let problem = ProfileEditor.problem(with: draft) { error = problem; return }
        busy = true; error = nil
        Task {
            defer { busy = false }
            do { try await model.save(draft) } catch { self.error = Friendly.message(error) }
        }
    }
}
