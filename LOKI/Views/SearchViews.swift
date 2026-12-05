import SwiftUI

/// Everything a Library search can narrow by. The quick filter menu sets a few of these;
/// Advanced search sets the rest.
struct LibraryQuery: Equatable {
    enum Kind: String, CaseIterable, Identifiable {
        case arguments = "Arguments", bills = "Bills"
        var id: String { rawValue }
    }
    enum Since: String, CaseIterable, Identifiable {
        case any = "Any time", week = "Past week", month = "Past month", year = "Past year"
        var id: String { rawValue }
        var days: Int? { switch self { case .any: nil; case .week: 7; case .month: 31; case .year: 365 } }
    }
    enum AI: String, CaseIterable, Identifiable {
        case any = "Either", assisted = "AI-assisted", without = "Written without AI"
        var id: String { rawValue }
    }
    enum Sort: String, CaseIterable, Identifiable {
        case newest = "Newest"
        case mostSound = "Most sound votes"
        case recentlyEdited = "Recently edited"
        case mostRefined = "Most refined"
        case mostContested = "Most evenly split"
        var id: String { rawValue }
    }

    var text = ""
    var groups: Set<String> = []
    var kind: Kind?
    var level: String?
    var place = ""
    var lawType: String?
    var author = ""
    var since: Since = .any
    var minSound = 0
    var verifiedOnly = false
    var hasCitations = false
    var usedInCourt = false
    var ai: AI = .any
    var sort: Sort = .newest
    /// True when the topics came from the member's interests, not a choice they made here.
    var groupsFromInterests = false

    static let empty = LibraryQuery()

    /// Anything beyond the search words.
    var hasFilters: Bool {
        var copy = self
        copy.text = ""
        copy.groupsFromInterests = false
        return copy != .empty
    }

    var isActive: Bool { !text.trimmingCharacters(in: .whitespaces).isEmpty || hasFilters }

    /// A short line for under the search bar.
    var summary: String {
        var parts: [String] = []
        if let kind { parts.append(kind.rawValue) }
        if !groups.isEmpty {
            parts.append(groupsFromInterests ? "Your interests" : groups.sorted().joined(separator: ", "))
        }
        if let level { parts.append(level) }
        if !place.isEmpty { parts.append(place) }
        if let lawType { parts.append(lawType) }
        if !author.isEmpty { parts.append("by \(author)") }
        if since != .any { parts.append(since.rawValue) }
        if minSound > 0 { parts.append("\(minSound)+ sound") }
        if verifiedOnly { parts.append("Verified") }
        if hasCitations { parts.append("With citations") }
        if usedInCourt { parts.append("Used in court") }
        if ai != .any { parts.append(ai.rawValue) }
        if sort != .newest { parts.append(sort.rawValue) }
        return parts.joined(separator: " · ")
    }

    func matches(_ p: Post) -> Bool {
        if let kind, (kind == .bills) != (p.kind == .bill) { return false }
        if !groups.isEmpty, !groups.contains(p.group) { return false }
        if let level, p.jurisdictionLevel != level { return false }
        if !place.isEmpty, !p.jurisdictionPlace.localizedCaseInsensitiveContains(place) { return false }
        if let lawType, p.lawType != lawType { return false }
        if !author.isEmpty, !(p.authorName ?? "").localizedCaseInsensitiveContains(author) { return false }
        if let days = since.days, p.createdAt < Date().addingTimeInterval(-Double(days) * 86_400) { return false }
        if p.soundCount < minSound { return false }
        if verifiedOnly, !p.communityVerified { return false }
        if hasCitations, p.citations.isEmpty { return false }
        if usedInCourt, p.courtUseCount == 0 { return false }
        switch ai {
        case .any: break
        case .assisted: if !p.aiAssisted { return false }
        case .without: if p.aiAssisted { return false }
        }
        let q = text.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty {
            let fields = [p.title, p.thesis, p.body, p.category, p.lawName, p.jurisdictionPlace, p.authorName ?? ""]
            // Every word must appear somewhere, in any order.
            for word in q.split(separator: " ") where !fields.contains(where: { $0.localizedCaseInsensitiveContains(word) }) {
                return false
            }
        }
        return true
    }

    func sorted(_ list: [Post]) -> [Post] {
        switch sort {
        case .newest: list.sorted { $0.createdAt > $1.createdAt }
        case .mostSound: list.sorted { ($0.soundCount, $0.createdAt) > ($1.soundCount, $1.createdAt) }
        case .recentlyEdited: list.sorted { $0.updatedAt > $1.updatedAt }
        case .mostRefined: list.sorted { $0.refineScore > $1.refineScore }
        case .mostContested:
            list.filter { $0.totalVotes > 0 }.sorted { split($0) < split($1) }
        }
    }

    private func split(_ p: Post) -> Double {
        abs(Double(p.soundCount - p.unsoundCount)) / Double(max(p.totalVotes, 1))
    }
}

/// Advanced search: a card that slides up over the Library.
struct AdvancedSearchSheet: View {
    @Binding var query: LibraryQuery
    let matchCount: (LibraryQuery) -> Int
    @Environment(\.dismiss) private var dismiss
    @State private var draft = LibraryQuery()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Words to find", text: $draft.text)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    Picker("Show", selection: $draft.kind) {
                        Text("Arguments and bills").tag(LibraryQuery.Kind?.none)
                        ForEach(LibraryQuery.Kind.allCases) { Text($0.rawValue).tag(Optional($0)) }
                    }
                }
                Section("Topics") {
                    ForEach(Legal.groups.map { $0.name }, id: \.self) { name in
                        Toggle(name, isOn: Binding(
                            get: { draft.groups.contains(name) },
                            set: { on in
                                if on { draft.groups.insert(name) } else { draft.groups.remove(name) }
                                draft.groupsFromInterests = false
                            }))
                    }
                }
                Section("Where and what law") {
                    Picker("Level", selection: $draft.level) {
                        Text("Any").tag(String?.none)
                        ForEach(Legal.levels.map { $0.name }, id: \.self) { Text($0).tag(Optional($0)) }
                    }
                    TextField("State, city or court", text: $draft.place)
                    Picker("Type of law", selection: $draft.lawType) {
                        Text("Any").tag(String?.none)
                        ForEach(Legal.lawTypes.map(\.name), id: \.self) { Text($0).tag(Optional($0)) }
                    }
                }
                Section("Who and when") {
                    TextField("Loki number", text: $draft.author)
                        .autocorrectionDisabled()
                    Picker("Posted", selection: $draft.since) {
                        ForEach(LibraryQuery.Since.allCases) { Text($0.rawValue).tag($0) }
                    }
                }
                Section("Quality") {
                    Picker("At least", selection: $draft.minSound) {
                        Text("Any votes").tag(0)
                        ForEach([5, 10, 25, 50], id: \.self) { Text("\($0) sound votes").tag($0) }
                    }
                    Toggle("Community verified only", isOn: $draft.verifiedOnly)
                    Toggle("Has citations", isOn: $draft.hasCitations)
                    Toggle("Used in court", isOn: $draft.usedInCourt)
                    Picker("AI", selection: $draft.ai) {
                        ForEach(LibraryQuery.AI.allCases) { Text($0.rawValue).tag($0) }
                    }
                }
                Section {
                    Picker("Sort by", selection: $draft.sort) {
                        ForEach(LibraryQuery.Sort.allCases) { Text($0.rawValue).tag($0) }
                    }
                }
                Section {
                    Button("Reset everything", role: .destructive) { draft = .empty }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.lokiBackground)
            .navigationTitle("Advanced search")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Show \(matchCount(draft))") {
                        query = draft
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .tint(Color.lokiAccent)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .onAppear { draft = query }
    }
}
