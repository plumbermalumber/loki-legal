import SwiftUI

/// Polls in Notifications: the community helps decide what LOKI builds next.
struct PollsSection: View {
    @Environment(Community.self) private var community
    @State private var error: String?

    var body: some View {
        let polls = community.polls.filter { $0.isOpen || $0.myChoice != nil }
        Group {
            if !polls.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    SectionLabel(text: "Have your say")
                    ForEach(polls.prefix(2)) { poll in
                        PollCard(poll: poll) { choice in
                            Task {
                                do { try await community.vote(poll, choice: choice); error = nil }
                                catch { self.error = Friendly.message(error) }
                            }
                        }
                    }
                    ErrorLine(text: error)
                }
            }
        }
        .task { await community.loadPolls() }
    }
}

struct PollCard: View {
    let poll: Poll
    let vote: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Poll", systemImage: "checklist")
                .font(LokiFont.uiBold(12, relativeTo: .caption)).foregroundStyle(Color.lokiBrass)
            Text(poll.question).font(LokiFont.serifBold(17)).foregroundStyle(Color.lokiInk)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(Array(poll.options.enumerated()), id: \.offset) { index, option in
                let choice = index + 1
                let mine = poll.myChoice == choice
                Button { vote(choice) } label: {
                    HStack {
                        Image(systemName: mine ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(mine ? Color.lokiAccent : Color.lokiMuted)
                        Text(option).font(LokiFont.ui(15)).foregroundStyle(Color.lokiInk)
                            .multilineTextAlignment(.leading)
                        Spacer()
                        if let counts = poll.counts, index < counts.count {
                            Text("\(counts[index])").font(LokiFont.uiBold(13)).foregroundStyle(Color.lokiMuted)
                        }
                    }
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!poll.isOpen)
                .accessibilityAddTraits(mine ? .isSelected : [])
            }
            Text(poll.isOpen
                 ? (poll.myChoice == nil ? "Votes are anonymous. Totals show after you vote. Closes \(poll.closesAt.formatted(date: .abbreviated, time: .omitted))." : "Thanks. You can change your vote until \(poll.closesAt.formatted(date: .abbreviated, time: .omitted)).")
                 : "Closed · \(poll.total) votes")
                .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lokiSurface(rim: .lokiBrass)
    }
}

/// Review page, moderators only: an announcement to everyone, a message to one member, or a poll.
struct ModeratorMessages: View {
    enum Mode: String, CaseIterable, Identifiable {
        case announce = "Everyone", direct = "One member", poll = "Poll"
        var id: String { rawValue }
    }

    @Environment(Community.self) private var community
    @State private var mode: Mode = .announce
    @State private var title = ""
    @State private var message = ""
    @State private var penName = ""
    @State private var options = ["", "", ""]
    @State private var days = 14
    @State private var busy = false
    @State private var result: String?
    @State private var error: String?
    @State private var confirm = false

    var body: some View {
        Card {
            SectionLabel(text: "Message the community")
            Picker("Send to", selection: $mode) {
                ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            switch mode {
            case .announce:
                LokiField(label: "Title", text: $title, prompt: "e.g. New: Challenge me")
                LokiField(label: "Message", text: $message, prompt: "What everyone should know", axis: .vertical, lines: 3...8)
                Text("Goes to every member's Notifications and lock screen. Use sparingly.")
                    .font(LokiFont.ui(12, relativeTo: .caption)).foregroundStyle(Color.lokiMuted)
            case .direct:
                LokiField(label: "Member's Loki number", text: $penName, prompt: "e.g. Loki 1234")
                LokiField(label: "Title", text: $title, prompt: "e.g. About your post")
                LokiField(label: "Message", text: $message, prompt: "Kind and clear", axis: .vertical, lines: 3...8)
            case .poll:
                LokiField(label: "Question", text: $title, prompt: "e.g. What should LOKI build next?")
                ForEach(options.indices, id: \.self) { i in
                    LokiField(label: "Choice \(i + 1)", text: $options[i], prompt: i < 2 ? "Required" : "Optional")
                }
                if options.count < 6 {
                    Button("Add a choice") { options.append("") }.font(LokiFont.ui(14))
                }
                Stepper("Open for \(days) days", value: $days, in: 1...60)
                    .font(LokiFont.ui(14))
            }
            ErrorLine(text: error)
            if let result {
                Label(result, systemImage: "checkmark.circle").font(LokiFont.ui(13)).foregroundStyle(Color.lokiOK)
            }
            PrimaryButton(title: mode == .poll ? "Ask everyone" : "Send", busy: busy) { confirm = true }
                .disabled(!ready || busy)
        }
        .confirmationDialog(mode == .direct ? "Send this to \(penName)?" : "Send this to every member?",
                            isPresented: $confirm, titleVisibility: .visible) {
            Button("Send") { send() }
            Button("Cancel", role: .cancel) {}
        }
        .onChange(of: mode) { result = nil; error = nil }
    }

    private var ready: Bool {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        switch mode {
        case .announce: return !t.isEmpty
        case .direct: return !t.isEmpty && !penName.trimmingCharacters(in: .whitespaces).isEmpty
        case .poll: return t.count >= 3 && options.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.count >= 2
        }
    }

    private func send() {
        busy = true
        error = nil
        result = nil
        Task {
            do {
                switch mode {
                case .announce:
                    let n = try await community.announce(title: title, body: message)
                    result = "Sent to \(n) members."
                case .direct:
                    try await community.message(penName: penName, title: title, body: message)
                    result = "Sent to \(penName)."
                case .poll:
                    try await community.createPoll(question: title, options: options, days: days)
                    result = "Poll sent to everyone."
                }
                title = ""; message = ""; penName = ""; options = ["", "", ""]
            } catch {
                self.error = Friendly.message(error)
            }
            busy = false
        }
    }
}
