import SwiftUI

/// Your posts, and the draft you're working on.
struct MyWorkView: View {
    @Environment(Library.self) private var library
    let onKeepWriting: () -> Void
    let onStartDraft: (String) -> Void

    @State private var draft = DraftStore.load()

    private var soundVotes: Int { library.mine.reduce(0) { $0 + $1.soundCount } }
    private var views: Int { library.mine.reduce(0) { $0 + ($1.viewCount ?? 0) } }

    /// Posts with edits waiting for a decision come first.
    private var myPosts: [Post] {
        library.mine.sorted { a, b in
            (a.openEditCount > 0 ? 0 : 1, b.createdAt) < (b.openEditCount > 0 ? 0 : 1, a.createdAt)
        }
    }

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

            IdeasSection(onStartDraft: onStartDraft)

            if !library.pendingEdits.isEmpty {
                Card {
                    SectionLabel(text: "Edits waiting for you · \(library.pendingEdits.count)")
                    ForEach(library.pendingEdits) { edit in
                        NavigationLink(value: edit.postID) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(edit.displayName) proposed an edit")
                                        .font(LokiFont.uiBold(14)).foregroundStyle(Color.lokiInk)
                                    Text(edit.postTitle)
                                        .font(LokiFont.serif(15)).foregroundStyle(Color.lokiInk.opacity(0.85))
                                        .lineLimit(2).multilineTextAlignment(.leading)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Color.lokiMuted)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    Text("Open the post, then Proposed edits, to accept or decline.")
                        .font(LokiFont.ui(12, relativeTo: .caption))
                        .foregroundStyle(Color.lokiMuted)
                }
            }

            if !library.mine.isEmpty {
                HStack(spacing: 0) {
                    stat("\(library.mine.count)", library.mine.count == 1 ? "Post" : "Posts")
                    stat("\(views)", views == 1 ? "View" : "Views")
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
                    ForEach(myPosts) { post in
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
