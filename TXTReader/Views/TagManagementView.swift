import SwiftUI

struct TagCount: Identifiable {
    let name: String
    let count: Int
    var id: String { name }
}

struct TagListView: View {
    @EnvironmentObject var library: LibraryStore

    private var tags: [TagCount] {
        var counts: [String: Int] = [:]
        for b in library.books { for t in b.tags { counts[t, default: 0] += 1 } }
        return counts.map { TagCount(name: $0.key, count: $0.value) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        List(tags) { tag in
            NavigationLink {
                TagEditView(tag: tag.name)
            } label: {
                HStack {
                    Text(tag.name)
                    Spacer()
                    Text("\(tag.count) 本").foregroundColor(.secondary)
                }
            }
        }
        .navigationTitle("标签管理")
    }
}

struct TagEditView: View {
    @EnvironmentObject var library: LibraryStore
    let tag: String

    @State private var newName = ""
    @State private var showRename = false

    private var books: [Book] { library.books.filter { $0.tags.contains(tag) } }

    var body: some View {
        List {
            Section("图书（\(books.count)）") {
                ForEach(books) { b in
                    Text(b.title).lineLimit(1)
                }
            }
            Section {
                Button("重命名 / 合并标签") {
                    newName = tag
                    showRename = true
                }
            }
        }
        .navigationTitle(tag)
        .navigationBarTitleDisplayMode(.inline)
        .alert("重命名 / 合并标签", isPresented: $showRename) {
            TextField("标签名", text: $newName)
            Button("确定") { rename() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("把「\(tag)」改为新名字；如果新名字已存在则合并")
        }
    }

    private func rename() {
        let n = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty, n != tag else { return }
        for var b in books {
            if !b.tags.contains(n) { b.tags.append(n) }
            b.tags.removeAll { $0 == tag }
            library.update(b)
        }
    }
}
