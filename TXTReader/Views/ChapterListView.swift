import SwiftUI

/// 目录
struct ChapterListView: View {
    @Environment(\.appPalette) private var palette
    let chapters: [Chapter]
    let currentIndex: Int
    let onSelect: (Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    private var filtered: [Chapter] {
        let kw = search.trimmingCharacters(in: .whitespaces)
        if kw.isEmpty { return chapters }
        return chapters.filter { $0.title.localizedCaseInsensitiveContains(kw) }
    }

    var body: some View {
        NavigationStack {
            List(filtered) { chapter in
                Button {
                    onSelect(chapter.index)
                    dismiss()
                } label: {
                    HStack {
                        Text(chapter.title).lineLimit(1)
                        Spacer()
                        if chapter.index == currentIndex {
                            Image(systemName: "checkmark").foregroundColor(.accentColor)
                        }
                    }
                }
                .foregroundColor(chapter.index == currentIndex ? .accentColor : .primary)
            }
            .searchable(text: $search, prompt: "搜索章节")
            .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("目录（\(chapters.count)）")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}
