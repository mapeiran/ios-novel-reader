import SwiftUI

enum TXTTextTools {
    static func removeEmptyLines(_ text: String) -> String {
        text.components(separatedBy: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            .joined(separator: "\n")
    }

    static func removeLineBreaks(_ text: String) -> String {
        let paras = text.components(separatedBy: "\n\n")
        return paras.map { p in
            p.components(separatedBy: "\n")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .joined()
        }.joined(separator: "\n\n")
    }

    static func addIndent(_ text: String) -> String {
        text.components(separatedBy: "\n").map { line in
            let t = line.trimmingCharacters(in: .whitespaces)
            return t.isEmpty ? line : "　　" + t
        }.joined(separator: "\n")
    }

    static func removeIndent(_ text: String) -> String {
        text.components(separatedBy: "\n").map { line in
            var l = line
            while l.hasPrefix("　") || l.hasPrefix("\t") || l.hasPrefix(" ") { l.removeFirst() }
            return l
        }.joined(separator: "\n")
    }
}

struct TXToolsView: View {
    @Environment(\.appPalette) private var palette
    var body: some View {
        List {
            Section("TXT 工具") {
                NavigationLink("TXT 编辑") { TXTBookPickerView(mode: .edit) }
                NavigationLink("TXT 合并") { TXTMergeView() }
                NavigationLink("TXT 拆分") { TXTBookPickerView(mode: .split) }
            }
            Section {
                Text("编辑/拆分直接生效，操作前建议先在「备份与恢复」导出备份。")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("TXT 工具")
    }
}

enum TXTPickerMode { case edit, split }

struct TXTBookPickerView: View {
    @Environment(\.appPalette) private var palette
    @EnvironmentObject var library: LibraryStore
    let mode: TXTPickerMode

    var body: some View {
        List(library.books) { book in
            if mode == .edit {
                NavigationLink(book.title) { TXTEditorView(book: book) }
            } else {
                NavigationLink(book.title) { TXTSplitView(book: book) }
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle(mode == .edit ? "选择要编辑的书" : "选择要拆分的书")
    }
}

struct TXTEditorView: View {
    @Environment(\.appPalette) private var palette
    @EnvironmentObject var library: LibraryStore
    let book: Book

    var body: some View {
        List(library.chapters(for: book)) { ch in
            NavigationLink {
                TXTChapterEditorView(book: book, chapterIndex: ch.index)
            } label: {
                Text(ch.title).lineLimit(1)
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("章节编辑")
    }
}

struct TXTChapterEditorView: View {
    @Environment(\.appPalette) private var palette
    @EnvironmentObject var library: LibraryStore
    let book: Book
    let chapterIndex: Int

    @State private var text = ""
    @State private var loaded = false
    @State private var message: String?

    var body: some View {
        TextEditor(text: $text)
            .font(.system(size: 15))
            .foregroundColor(palette.textPrimary)
            .scrollContentBackground(.hidden)
            .background(palette.background)
            .padding(4)
            .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle(chapterTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Menu("工具") {
                        Button("去空行") { text = TXTTextTools.removeEmptyLines(text) }
                        Button("去段内换行") { text = TXTTextTools.removeLineBreaks(text) }
                        Button("段首缩进") { text = TXTTextTools.addIndent(text) }
                        Button("移除缩进") { text = TXTTextTools.removeIndent(text) }
                    }
                    Button("保存") { save() }
                }
            }
            .onAppear(perform: load)
            .alert("提示", isPresented: Binding(get: { message != nil },
                                               set: { if !$0 { message = nil } })) {
                Button("好", role: .cancel) { message = nil }
            } message: { Text(message ?? "") }
    }

    private var chapterTitle: String {
        let chapters = library.chapters(for: book)
        guard chapters.indices.contains(chapterIndex) else { return "编辑" }
        return chapters[chapterIndex].title
    }

    private func load() {
        guard !loaded else { return }
        text = BookTextService.chapterText(of: book, at: chapterIndex, chapters: library.chapters(for: book))
        loaded = true
    }

    private func save() {
        do {
            let (_, chapters) = try BookTextService.saveChapterEdit(book, chapterIndex: chapterIndex,
                                                                    newText: text, library: library)
            message = "已保存，重新分章后共 \(chapters.count) 章"
        } catch {
            message = "保存失败：\(error.localizedDescription)"
        }
    }
}

struct TXTMergeView: View {
    @Environment(\.appPalette) private var palette
    @EnvironmentObject var library: LibraryStore
    @State private var selected: Set<UUID> = []
    @State private var title = ""
    @State private var message: String?

    var body: some View {
        Form {
            Section("选择要合并的书（按列表顺序拼接）") {
                ForEach(library.books) { book in
                    Button {
                        if selected.contains(book.id) { selected.remove(book.id) } else { selected.insert(book.id) }
                    } label: {
                        HStack {
                            Image(systemName: selected.contains(book.id) ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(selected.contains(book.id) ? .accentColor : .secondary)
                            Text(book.title)
                        }
                    }
                    .foregroundColor(.primary)
                }
            }
            Section {
                TextField("合并后的书名（可空）", text: $title)
                Button("合并 \(selected.count) 本") { merge() }
                    .disabled(selected.count < 2)
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("TXT 合并")
        .alert("提示", isPresented: Binding(get: { message != nil },
                                           set: { if !$0 { message = nil } })) {
            Button("好", role: .cancel) { message = nil }
        } message: { Text(message ?? "") }
    }

    private func merge() {
        let list = library.books.filter { selected.contains($0.id) }
        do {
            let (book, chapters) = try BookTextService.merge(list, title: title, library: library)
            message = "已合并为《\(book.title)》，共 \(chapters.count) 章"
            selected.removeAll()
            title = ""
        } catch {
            message = "合并失败：\(error.localizedDescription)"
        }
    }
}

struct TXTSplitView: View {
    @Environment(\.appPalette) private var palette
    @EnvironmentObject var library: LibraryStore
    let book: Book

    @State private var from = 0
    @State private var to = 0
    @State private var title = ""
    @State private var message: String?

    var body: some View {
        let chapters = library.chapters(for: book)
        Form {
            Section("选择章节范围") {
                Picker("起始章节", selection: $from) {
                    ForEach(chapters) { ch in
                        Text("\(ch.index + 1). \(ch.title)").tag(ch.index)
                    }
                }
                Picker("结束章节", selection: $to) {
                    ForEach(chapters) { ch in
                        Text("\(ch.index + 1). \(ch.title)").tag(ch.index)
                    }
                }
            }
            Section {
                TextField("新书书名（可空）", text: $title)
                Button("拆分为新书") { split() }
                    .disabled(from > to || chapters.isEmpty)
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("TXT 拆分")
        .onAppear {
            if chapters.count > 0 && to == 0 { to = chapters.count - 1 }
        }
        .alert("提示", isPresented: Binding(get: { message != nil },
                                           set: { if !$0 { message = nil } })) {
            Button("好", role: .cancel) { message = nil }
        } message: { Text(message ?? "") }
    }

    private func split() {
        do {
            let (nb, cs) = try BookTextService.split(book, from: from, to: to, title: title, library: library)
            message = "已拆分为《\(nb.title)》，共 \(cs.count) 章"
        } catch {
            message = "拆分失败：\(error.localizedDescription)"
        }
    }
}
