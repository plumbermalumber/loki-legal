import SwiftUI

/// Your posts, and the draft you're working on.
struct MyWorkView: View {
    @Environment(Library.self) private var library
    let onKeepWriting: () -> Void

    @State private var draft = DraftStore.load()

    private var soundVotes: Int { library.mine.reduce(0) { $0 + $1.soundCount } }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !draft.isEmpty {
                Card {
                    SectionLabel(text: "Draft in progress")
                    Text(draft.title.isEmpty ? "Untitled \(draft.kind.label.lowercased())" : draft.title)
                        .font(LokiFont.serifBold(18))
                        .foregroundStyle(Color.lokiInk)
                    Text("Saved on this iPhone only.")
                        .font(LokiFont.ui(13, relativeTo: .footnote))
                        .foregroundStyle(Color.lokiMuted)
                    PrimaryButton(title: "Keep writing", action: onKeepWriting)
                }
            }

            if !library.mine.isEmpty {
                HStack(spacing: 0) {
                    stat("\(library.mine.count)", library.mine.count == 1 ? "Post" : "Posts")
                    stat("\(library.mine.filter(\.communityVerified).count)", "Community verified")
                    stat("\(soundVotes)", soundVotes == 1 ? "Sound vote" : "Sound votes")
                }
                .padding(.vertical, 4)
            }

            if !library.loaded {
                ProgressView().tint(Color.lokiMuted).frame(maxWidth: .infinity).padding(.vertical, 30)
            } else if library.mine.isEmpty {
                Card {
                    SectionLabel(text: "Nothing posted yet")
                    Text("Your arguments and bills will gather here, along with the edits others propose to them.")
                        .font(LokiFont.serif(17))
                        .foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(library.mine) { post in
                        NavigationLink(value: post.id) { PostCard(post: post) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
        .onAppear { draft = DraftStore.load() }
    }

    private func stat(_ number: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(number)
                .font(LokiFont.display(28, relativeTo: .title))
                .foregroundStyle(Color.lokiInk)
            Text(label)
                .font(LokiFont.ui(12, relativeTo: .caption))
                .foregroundStyle(Color.lokiMuted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
