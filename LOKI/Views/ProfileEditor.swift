import SwiftUI
import Supabase

/// Pen name, role, bio and interests. Used for first-time setup and for editing.
struct ProfileEditor: View {
    @Binding var draft: Profile

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                LokiField(label: "Your name on LOKI", text: $draft.penName, prompt: "Amicus 1234, or a pen name")
                    .textInputAutocapitalization(.words)
                    .textContentType(.nickname)
                Text("Keep your anonymous Amicus handle (amicus: friend of the court), or choose a pen name. Never your real name unless you want it.")
                    .font(LokiFont.ui(13, relativeTo: .footnote))
                    .foregroundStyle(Color.lokiMuted)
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

            VStack(alignment: .leading, spacing: 6) {
                LokiField(label: "Short bio (optional)", text: $draft.bio, prompt: "A line or two about you", axis: .vertical, lines: 2...5)
                HStack {
                    Toggle(isOn: $draft.bioAI) {
                        Text("✦ AI helped write this")
                            .font(LokiFont.ui(14))
                            .foregroundStyle(Color.lokiInk)
                    }
                    .toggleStyle(.switch)
                }
                HStack {
                    Text(draft.bioAI ? "Your bio will show an AI-assisted label." : "Leave off if you wrote it yourself.")
                    Spacer()
                    Text("\(draft.bio.count)/\(Profile.bioLimit)")
                        .foregroundStyle(draft.bio.count > Profile.bioLimit ? Color.lokiWarn : Color.lokiMuted)
                        .accessibilityLabel("\(draft.bio.count) of \(Profile.bioLimit) characters")
                }
                .font(LokiFont.ui(13, relativeTo: .footnote))
                .foregroundStyle(Color.lokiMuted)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Interests").font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiInk)
                FlowChips(options: Profile.interestOptions, selected: $draft.interests)
            }
        }
    }

    static func problem(with p: Profile) -> String? {
        let name = p.penName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !Profile.penNameRange.contains(name.count) {
            return "Names need \(Profile.penNameRange.lowerBound) to \(Profile.penNameRange.upperBound) characters."
        }
        if p.bio.trimmingCharacters(in: .whitespacesAndNewlines).count > Profile.bioLimit {
            return "Bios can be up to \(Profile.bioLimit) characters."
        }
        return nil
    }
}

/// Tappable chips that wrap onto new lines.
struct FlowChips: View {
    let options: [String]
    @Binding var selected: [String]

    var body: some View {
        WrapLayout(spacing: 8) {
            ForEach(options, id: \.self) { option in
                let on = selected.contains(option)
                Button {
                    if on { selected.removeAll { $0 == option } } else { selected.append(option) }
                } label: {
                    Text(option)
                        .font(LokiFont.ui(14))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .frame(minHeight: 36)
                        .foregroundStyle(on ? Color.lokiAccentInk : Color.lokiInk)
                        .background(on ? Color.lokiAccent : Color.lokiSurface, in: Capsule())
                        .overlay(Capsule().stroke(on ? Color.clear : Color.lokiLine, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                .sensoryFeedback(.selection, trigger: on)
            }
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
                    Text("This is all we ask. No photo, phone number or location. You start with an anonymous handle.")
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
        .background(Color.lokiBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .keyboardDoneButton()
        }
        .task {
            // Start everyone with a fresh anonymous handle they can keep or change.
            if draft.penName.isEmpty, let handle: String = try? await supabase.rpc("suggest_handle").execute().value {
                draft.penName = handle
            }
        }
    }

    private func save() {
        guard let id = model.userID else { return }
        draft.id = id
        if let problem = ProfileEditor.problem(with: draft) { error = problem; return }
        busy = true; error = nil
        Task {
            defer { busy = false }
            do { try await model.save(draft) } catch { self.error = Friendly.message(error) }
        }
    }
}
