import SwiftUI

/// 书籍合并：选目标书 + 来源书，合并数据后删除来源
struct BookMergeView: View {
    @EnvironmentObject var library: LibraryStore
    @State private var targetID: UUID?
    @State private var sourceID: UUID?

    private var target: Book? { library.books.first { $0.id == targetID } }
    private var source: Book? { library.books.first { $0.id == sourceID } }

    var body: some View {
        Form {
            Section("保留的书（目标）") {
                Picker("目标", selection: Binding(
                    get: { targetID?.uuidString ?? "" },
                    set: { targetID = UUID(uuidString: $0) })) {
                    Text("请选择").tag("")
                    ForEach(library.books) { b in Text(b.title).tag(b.id.uuidString) }
                }
            }
            Section("合并进来并删除的书（来源）") {
                Picker("来源", selection: Binding(
                    get: { sourceID?.uuidString ?? "" },
                    set: { sourceID = UUID(uuidString: $0) })) {
                    Text("请选择").tag("")
                    ForEach(library.books) { b in Text(b.title).tag(b.id.uuidString) }
                }
            }
            Section {
                Button("合并") { merge() }
                    .disabled(target == nil || source == nil || targetID == sourceID)
            }
            Section {
                Text("会把来源书的书签、笔记、划线、阅读统计、标签合并到目标书，然后删除来源书。正文以目标书为准。")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .navigationTitle("书籍合并")
    }

    private func merge() {
        guard let t = target, let s = source, t.id != s.id else { return }
        BookMergeService.merge(source: s, into: t, library: library)
        sourceID = nil
    }
}
