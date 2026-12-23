import SwiftUI

struct ChapterLine: Identifiable {
    let id: Int
    let offset: Int
    let text: String
}

/// 手动分章：勾选书籍中的行作为章节起点
struct ManualChapterView: View {
    @EnvironmentObject var library: LibraryStore
    @Environment(\.appPalette) private var palette
    let book: Book

    @State private var lines: [ChapterLine] = []
    @State private var selected: Set<Int> = []
    @State private var keyword = ""
    @State private var loaded = false
    @State private var message: String?

    private var filtered: [ChapterLine] {
        let k = keyword.trimmingCharacters(in: .whitespaces)
        if k.isEmpty { return lines }
        return lines.filter { $0.text.localizedCaseInsensitiveContains(k) }
    }

    var body: some View {
        List(filtered) { line in
            Button { toggle(line) } label: {
                HStack(spacing: 8) {
                    Image(systemName: selected.contains(line.id) ? "checkmark.circle.fill" : "circle")
                        .foregroundColor(selected.contains(line.id) ? .accentColor : .secondary)
                    Text(line.text.isEmpty ? "（空行）" : line.text)
                        .lineLimit(1)
                        .foregroundColor(line.text.isEmpty ? .secondary : .primary)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .searchable(text: $keyword, prompt: "搜索行文本")
        .navigationTitle("手动分章")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("应用") { apply() }.disabled(selected.isEmpty)
            }
        }
        .onAppear(perform: load)
        .alert("提示", isPresented: Binding(get: { message != nil },
                                           set: { if !$0 { message = nil } })) {
            Button("好", role: .cancel) { message = nil }
        } message: { Text(message ?? "") }
    }

    private func toggle(_ line: ChapterLine) {
        if selected.contains(line.id) { selected.remove(line.id) } else { selected.insert(line.id) }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        let text = BookTextService.fullText(of: book)
        var off = 0
        var out: [ChapterLine] = []
        for (i, raw) in text.components(separatedBy: "\n").enumerated() {
            out.append(ChapterLine(id: i, offset: off, text: raw.trimmingCharacters(in: .whitespaces)))
            off += (raw as NSString).length + 1
        }
        lines = out

        var offsetToLine: [Int: Int] = [:]
        for l in out { offsetToLine[l.offset] = l.id }
        var set = Set<Int>()
        for ch in library.chapters(for: book) {
            if let li = offsetToLine[ch.start] { set.insert(li) }
        }
        selected = set
    }

    private func apply() {
        let text = BookTextService.fullText(of: book)
        let total = (text as NSString).length
        let idx = selected.sorted()
        var chapters: [Chapter] = []
        for (k, li) in idx.enumerated() {
            let line = lines[li]
            let start = line.offset
            let end = (k + 1 < idx.count) ? lines[idx[k + 1]].offset : total
            guard end > start else { continue }
            let t = line.text
            chapters.append(Chapter(index: chapters.count,
                                    title: t.isEmpty ? "第 \(chapters.count + 1) 章" : String(t.prefix(50)),
                                    start: start, end: end))
        }
        guard !chapters.isEmpty else { message = "请至少勾选一个章节行"; return }
        library.setBookAndChapters(book, chapters: chapters)
        message = "已手动分为 \(chapters.count) 章"
    }
}
