import SwiftUI

struct AuthorGroup: Identifiable {
    let name: String
    let count: Int
    var id: String { name }
}

/// 作者管理：按作者分组 → 查看/重命名
struct AuthorListView: View {
    @Environment(\.appPalette) private var palette
    @EnvironmentObject var library: LibraryStore

    private var groups: [AuthorGroup] {
        var counts: [String: Int] = [:]
        for b in library.books {
            let name = displayAuthor(b)
            counts[name, default: 0] += 1
        }
        return counts.map { AuthorGroup(name: $0.key, count: $0.value) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        List(groups) { g in
            NavigationLink {
                AuthorBooksView(author: g.name)
            } label: {
                HStack {
                    Text(g.name)
                    Spacer()
                    Text("\(g.count) 本").foregroundColor(.secondary)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("作者管理")
    }

    private func displayAuthor(_ b: Book) -> String {
        let t = b.author?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return t.isEmpty ? "未知作者" : t
    }
}

struct AuthorBooksView: View {
    @Environment(\.appPalette) private var palette
    @EnvironmentObject var library: LibraryStore
    let author: String

    @State private var newName = ""
    @State private var showRename = false
    @State private var message: String?

    private var books: [Book] {
        library.books.filter { displayAuthor($0) == author }
    }

    var body: some View {
        List(books) { book in
            VStack(alignment: .leading, spacing: 2) {
                Text(book.title).lineLimit(1)
                Text("\(book.chapterCount) 章 · \(Int(book.progress * 100))%")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle(author)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("重命名") {
                    newName = (author == "未知作者") ? "" : author
                    showRename = true
                }
            }
        }
        .alert("重命名作者", isPresented: $showRename) {
            TextField("作者名（留空 = 未知作者）", text: $newName)
            Button("确定") { rename() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将把 \(books.count) 本书的作者改为新名字")
        }
    }

    private func displayAuthor(_ b: Book) -> String {
        let t = b.author?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return t.isEmpty ? "未知作者" : t
    }

    private func rename() {
        let n = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        let value: String? = n.isEmpty ? nil : n
        for var b in books {
            b.author = value
            library.update(b)
        }
    }
}
