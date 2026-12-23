import SwiftUI
import UniformTypeIdentifiers

enum ShelfSort: String, CaseIterable, Identifiable {
    case added = "添加时间"
    case lastRead = "阅读时间"
    case title = "书名"
    case progress = "阅读进度"
    var id: String { rawValue }
}

struct BookshelfView: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var settings: ReaderSettings

    @State private var searchText = ""
    @State private var sort: ShelfSort = .added
    @State private var readingBook: Book?
    @State private var showImporter = false
    @State private var importing = false
    @State private var message: String?
    @State private var gridLayout = true

    private var displayedBooks: [Book] {
        var list = library.books
        let kw = searchText.trimmingCharacters(in: .whitespaces)
        if !kw.isEmpty {
            list = list.filter { $0.title.localizedCaseInsensitiveContains(kw) || ($0.author ?? "").localizedCaseInsensitiveContains(kw) }
        }
        switch sort {
        case .added: list.sort { $0.addedAt > $1.addedAt }
        case .lastRead: list.sort { ($0.lastReadAt ?? .distantPast) > ($1.lastReadAt ?? .distantPast) }
        case .title: list.sort { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        case .progress: list.sort { $0.progress > $1.progress }
        }
        return list
    }

    var body: some View {
        NavigationStack {
            Group {
                if library.books.isEmpty {
                    emptyState
                } else if gridLayout {
                    grid
                } else {
                    list
                }
            }
            .navigationTitle("书架")
            .searchable(text: $searchText, prompt: "搜索书名 / 作者")
            .toolbar {
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button { gridLayout.toggle() } label: {
                        Image(systemName: gridLayout ? "list.bullet" : "square.grid.2x2")
                    }
                    Menu {
                        Picker("排序", selection: $sort) {
                            ForEach(ShelfSort.allCases) { Text($0.rawValue).tag($0) }
                        }
                        Divider()
                        Button { showImporter = true } label: { Label("导入 TXT", systemImage: "plus") }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.plainText, .text], allowsMultipleSelection: true) { result in
                handleImport(result)
            }
            .overlay {
                if importing { ProgressView("导入中…").padding(20).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12)) }
            }
            .alert("提示", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("好", role: .cancel) { message = nil }
            } message: { Text(message ?? "") }
            .fullScreenCover(item: $readingBook) { book in
                ReaderContainerView(book: book)
                    .environmentObject(library)
                    .environmentObject(settings)
            }
        }
    }

    private var grid: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 16)], spacing: 20) {
                ForEach(displayedBooks) { book in
                    Button { readingBook = book } label: { gridCell(book) }
                        .buttonStyle(.plain)
                        .contextMenu { contextMenu(book) }
                }
            }
            .padding(16)
        }
    }

    private var list: some View {
        List(displayedBooks) { book in
            Button { readingBook = book } label: { listCell(book) }
                .buttonStyle(.plain)
                .contextMenu { contextMenu(book) }
        }
    }

    private func gridCell(_ book: Book) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            BookCoverView(book: book, width: 100, height: 132)
            Text(book.title).font(.subheadline).lineLimit(1).foregroundColor(.primary)
            HStack(spacing: 4) {
                ProgressView(value: min(max(book.progress, 0), 1)).tint(.accentColor)
                Text("\(Int(book.progress * 100))%").font(.caption2).foregroundColor(.secondary)
            }
            Text("\(book.chapterCount) 章").font(.caption2).foregroundColor(.secondary)
        }
    }

    private func listCell(_ book: Book) -> some View {
        HStack(spacing: 12) {
            BookCoverView(book: book, width: 44, height: 60)
            VStack(alignment: .leading, spacing: 4) {
                Text(book.title).font(.headline).lineLimit(1)
                Text("\(book.chapterCount) 章 · \(Int(book.progress * 100))%")
                    .font(.caption).foregroundColor(.secondary)
                if let last = book.lastReadAt { Text(last, style: .date).font(.caption2).foregroundColor(.secondary) }
            }
        }
    }

    @ViewBuilder
    private func contextMenu(_ book: Book) -> some View {
        Button { readingBook = book } label: { Label("阅读", systemImage: "book") }
        Button { library.toggleFavorite(book) } label: {
            Label(book.isFavorite ? "取消收藏" : "收藏", systemImage: book.isFavorite ? "star.slash" : "star")
        }
        Menu("阅读状态") {
            ForEach(ReadingStatus.allCases) { st in
                Button(st.rawValue) { library.setStatus(book, st) }
            }
        }
        Divider()
        Button(role: .destructive) { library.delete(book) } label: { Label("删除", systemImage: "trash") }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "books.vertical").font(.system(size: 48)).foregroundColor(.secondary)
            Text("书架为空").font(.headline)
            Text("点右上角「…」→ 导入 TXT").font(.footnote).foregroundColor(.secondary)
            Button("导入 TXT") { showImporter = true }.buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            message = "导入失败：\(error.localizedDescription)"
        case .success(let urls):
            guard !urls.isEmpty else { return }
            importing = true
            Task {
                let service = BookImportService(storage: library.storage)
                var ok = 0, fail = 0
                for url in urls {
                    do {
                        let (book, chapters) = try await service.importTXT(from: url)
                        await MainActor.run { library.add(book, chapters: chapters) }
                        ok += 1
                    } catch { fail += 1 }
                }
                await MainActor.run {
                    importing = false
                    if fail > 0 { message = "成功 \(ok) 本，失败 \(fail) 本" }
                }
            }
        }
    }
}
