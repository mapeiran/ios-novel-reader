import SwiftUI

/// 书签列表
struct BookmarksView: View {
    let book: Book
    let onSelect: (Bookmark) -> Void
    @ObservedObject var store = BookmarkStore.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                let list = store.forBook(book.id)
                if list.isEmpty {
                    Text("暂无书签").foregroundColor(.secondary)
                } else {
                    ForEach(list) { mark in
                        Button { onSelect(mark); dismiss() } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(mark.excerpt).lineLimit(2).foregroundColor(.primary)
                                Text(mark.createdAt, style: .date).font(.caption2).foregroundColor(.secondary)
                            }
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) { store.remove(mark) } label: { Label("删除", systemImage: "trash") }
                        }
                    }
                }
            }
            .navigationTitle("书签")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}
