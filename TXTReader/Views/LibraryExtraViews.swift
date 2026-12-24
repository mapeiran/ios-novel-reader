import SwiftUI

/// 我的下载（按添加时间倒序）
struct MyDownloadsView: View {
    @EnvironmentObject var library: LibraryStore
    @Environment(\.appPalette) private var palette

    private var books: [Book] { library.books.sorted { $0.addedAt > $1.addedAt } }

    private func sizeText(_ n: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: n, countStyle: .file)
    }

    var body: some View {
        List(books) { book in
            VStack(alignment: .leading, spacing: 4) {
                Text(book.title).foregroundColor(palette.textPrimary).lineLimit(2)
                HStack(spacing: 8) {
                    Text(sizeText(book.fileSize)).font(.caption).foregroundColor(palette.textSecondary)
                    Text(book.addedAt, style: .date).font(.caption).foregroundColor(palette.textSecondary)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("我的下载")
    }
}

/// 笔记 / 划线列表
struct NotesListView: View {
    @EnvironmentObject var library: LibraryStore
    @ObservedObject private var notes = NoteStore.shared
    @ObservedObject private var highlights = HighlightStore.shared
    @Environment(\.appPalette) private var palette

    private func bookTitle(_ id: UUID) -> String {
        library.books.first(where: { $0.id == id })?.title ?? "未知书籍"
    }

    var body: some View {
        List {
            Section("笔记") {
                if notes.notes.isEmpty {
                    Text("还没有笔记").foregroundColor(palette.textSecondary)
                }
                ForEach(notes.notes.sorted { $0.createdAt > $1.createdAt }) { n in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(n.quote).font(.subheadline).foregroundColor(palette.textPrimary).lineLimit(3)
                        if !n.comment.isEmpty {
                            Text(n.comment).font(.caption).foregroundColor(palette.textSecondary)
                        }
                        Text(bookTitle(n.bookId)).font(.caption2).foregroundColor(palette.textTertiary)
                    }
                }
            }
            Section("划线") {
                if highlights.highlights.isEmpty {
                    Text("还没有划线").foregroundColor(palette.textSecondary)
                }
                ForEach(highlights.highlights.sorted { $0.createdAt > $1.createdAt }) { h in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(h.quote).font(.subheadline).foregroundColor(palette.textPrimary).lineLimit(3)
                        if !h.note.isEmpty {
                            Text(h.note).font(.caption).foregroundColor(palette.textSecondary)
                        }
                        Text(bookTitle(h.bookId)).font(.caption2).foregroundColor(palette.textTertiary)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("笔记")
    }
}

/// 回收站
struct TrashView: View {
    @EnvironmentObject var library: LibraryStore
    @Environment(\.appPalette) private var palette

    var body: some View {
        List {
            if library.trash.isEmpty {
                Text("回收站是空的").foregroundColor(palette.textSecondary)
            }
            ForEach(library.trash) { book in
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(book.title).foregroundColor(palette.textPrimary).lineLimit(2)
                        Text(book.addedAt, style: .date).font(.caption).foregroundColor(palette.textSecondary)
                    }
                    Spacer()
                    Button("恢复") { library.restore(book) }
                    Button(role: .destructive) { library.permanentlyDelete(book) } label: {
                        Image(systemName: "trash")
                    }
                }
            }
            if !library.trash.isEmpty {
                Button(role: .destructive) { library.emptyTrash() } label: { Text("清空回收站") }
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("回收站")
    }
}

/// 书库「文件」页
struct FilesView: View {
    @EnvironmentObject var library: LibraryStore
    @Environment(\.appPalette) private var palette

    private var uncategorized: [Book] { library.books.filter { $0.categoryID == nil } }

    private func booksWithSource(_ source: String) -> [Book] {
        let ids = ImportSourceStore.shared.bookIDs(source)
        return library.books.filter { ids.contains($0.id.uuidString) }
    }

    private var docsFilesCount: Int {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let items = (try? FileManager.default.contentsOfDirectory(at: docs, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
        return items.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == false }.count
    }

    var body: some View {
        List {
            Section("手机上的文件") {
                NavigationLink { BookFileList(title: "所有文件", books: library.books) } label: { fileRow("所有文件", library.books.count) }
                NavigationLink { BookFileList(title: "应用文档目录下的文件", books: []) } label: { fileRow("应用文档目录下的文件", docsFilesCount) }
                NavigationLink { BookFileList(title: "从其它应用打开的文件", books: booksWithSource("other")) } label: {
                    fileRow("从其它应用打开的文件", booksWithSource("other").count)
                }
                NavigationLink { BookFileList(title: "解压压缩的文件", books: booksWithSource("zip")) } label: {
                    fileRow("解压压缩的文件", booksWithSource("zip").count)
                }
                NavigationLink { BookFileList(title: "使用 WiFi 上传的文件", books: booksWithSource("wifi")) } label: {
                    fileRow("使用 WiFi 上传的文件", booksWithSource("wifi").count)
                }
            }
            Section("未分类") {
                NavigationLink { BookFileList(title: "未分类", books: uncategorized) } label: { fileRow("未分类", uncategorized.count) }
            }
            Section {
                Text("从各种渠道导入的文件").font(.caption).foregroundColor(.secondary)
                Text("尚未分配到任何分类的文件").font(.caption).foregroundColor(.secondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("文件")
    }

    private func fileRow(_ title: String, _ count: Int) -> some View {
        HStack {
            Text(title).foregroundColor(palette.textPrimary)
            Spacer()
            Text("\(count)").foregroundColor(palette.textSecondary)
        }
    }

    private func plainRow(_ title: String, _ count: Int) -> some View {
        fileRow(title, count)
    }
}

/// 文件列表（简单书名 + 大小）
struct BookFileList: View {
    let title: String
    let books: [Book]
    @Environment(\.appPalette) private var palette

    var body: some View {
        List {
            if books.isEmpty {
                Text("没有文件").foregroundColor(palette.textSecondary)
            }
            ForEach(books) { book in
                VStack(alignment: .leading, spacing: 3) {
                    Text(book.title).foregroundColor(palette.textPrimary).lineLimit(2)
                    Text(ByteCountFormatter.string(fromByteCount: book.fileSize, countStyle: .file) + " · " + (book.author ?? ""))
                        .font(.caption).foregroundColor(palette.textSecondary)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle(title)
    }
}
