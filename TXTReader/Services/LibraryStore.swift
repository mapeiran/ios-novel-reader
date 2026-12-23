import Foundation
import Combine

/// 书架数据：书籍、章节、阅读进度
final class LibraryStore: ObservableObject {
    @Published private(set) var books: [Book] = []
    private var chaptersMap: [String: [Chapter]] = [:]
    private var records: [String: ReadingRecord] = [:]
    @Published private(set) var trash: [Book] = []
    let storage: Storage
    private var trashFile: URL { storage.root.appendingPathComponent("trash.json") }

    init(storage: Storage = Storage()) {
        self.storage = storage
        if let list = storage.read([Book].self, from: storage.booksFile) {
            books = list
        } else if let data = try? Data(contentsOf: storage.booksFile),
                  let legacy = try? JSONDecoder().decode([LegacyBook].self, from: data) {
            // 重写前旧版 Book 结构 → 迁移到新模型
            books = legacy.map { old in
                var b = Book(id: old.id, title: old.title, filePath: old.filePath)
                b.author = old.author
                b.encoding = old.encoding ?? "UTF-8"
                b.fileSize = old.fileSize ?? 0
                b.totalChars = old.totalChars ?? 0
                b.chapterCount = old.chapterCount ?? 0
                b.addedAt = old.addedAt ?? Date()
                b.lastReadAt = old.lastReadAt
                b.progress = old.progress ?? 0
                return b
            }
            for b in books {
                let text = (try? String(contentsOfFile: b.filePath, encoding: .utf8)) ?? ""
                chaptersMap[b.id.uuidString] = ChapterParser.parse(text: text)
                books[books.firstIndex(where: { $0.id == b.id })!].chapterCount = chaptersMap[b.id.uuidString]?.count ?? 0
            }
            saveBooks(); saveChapters()
        }

        if let map = storage.read([String: ReadingRecord].self, from: storage.progressFile) {
            records = map
        } else if let data = try? Data(contentsOf: storage.progressFile),
                  let oldMap = try? JSONDecoder().decode([UUID: ReadingRecord].self, from: data) {
            records = Dictionary(uniqueKeysWithValues: oldMap.map { ($0.key.uuidString, $0.value) })
            saveRecords()
        }

        if let map = storage.read([String: [Chapter]].self, from: storage.chaptersFile) {
            chaptersMap = map
        }

        // 旧版按书存的章节文件回退（chapters-<uuid>.json）
        var migrated = false
        for i in books.indices {
            let key = books[i].id.uuidString
            if (chaptersMap[key]?.isEmpty ?? true) {
                let perBook = storage.root.appendingPathComponent("chapters-\(key).json")
                if let list = storage.read([Chapter].self, from: perBook), !list.isEmpty {
                    chaptersMap[key] = list
                    books[i].chapterCount = list.count
                    migrated = true
                }
            }
        }
        if migrated { saveBooks(); saveChapters() }

        // 修复重装后旧绝对路径失效：按当前 Books 目录 + 文件名重新定位
        var pathFixed = false
        for i in books.indices {
            if !FileManager.default.fileExists(atPath: books[i].filePath) {
                let name = URL(fileURLWithPath: books[i].filePath).lastPathComponent
                let candidate = storage.booksDirectory.appendingPathComponent(name).path
                if FileManager.default.fileExists(atPath: candidate) {
                    books[i].filePath = candidate
                    pathFixed = true
                }
            }
        }
        if pathFixed { saveBooks() }

        trash = storage.read([Book].self, from: trashFile) ?? []

        for i in books.indices {
            if let r = records[books[i].id.uuidString] { books[i].progress = r.percent }
        }
    }

    private struct LegacyBook: Codable {
        var id: UUID
        var title: String
        var author: String?
        var filePath: String
        var encoding: String?
        var fileSize: Int64?
        var totalChars: Int?
        var chapterCount: Int?
        var addedAt: Date?
        var lastReadAt: Date?
        var progress: Double?
    }

    func chapters(for book: Book) -> [Chapter] {
        chaptersMap[book.id.uuidString] ?? []
    }

    var allRecords: [ReadingRecord] { Array(records.values) }

    func replaceAll(_ newBooks: [Book], chapterMap: [String: [Chapter]], recordMap: [String: ReadingRecord]) {
        books = newBooks
        chaptersMap = chapterMap
        records = recordMap
        for i in books.indices {
            if let r = records[books[i].id.uuidString] { books[i].progress = r.percent }
        }
        saveBooks(); saveChapters(); saveRecords()
    }

    func add(_ book: Book, chapters: [Chapter]) {
        books.append(book)
        chaptersMap[book.id.uuidString] = chapters
        saveBooks(); saveChapters()
    }

    func delete(_ book: Book) {
        books.removeAll { $0.id == book.id }
        if !trash.contains(where: { $0.id == book.id }) { trash.insert(book, at: 0) }
        saveBooks(); saveTrash()
    }

    func restore(_ book: Book) {
        trash.removeAll { $0.id == book.id }
        if !books.contains(where: { $0.id == book.id }) { books.append(book) }
        saveBooks(); saveTrash()
    }

    func permanentlyDelete(_ book: Book) {
        trash.removeAll { $0.id == book.id }
        chaptersMap.removeValue(forKey: book.id.uuidString)
        records.removeValue(forKey: book.id.uuidString)
        storage.deleteBookFiles(for: book.id)
        saveTrash(); saveChapters(); saveRecords()
    }

    func emptyTrash() {
        let all = trash
        trash.removeAll()
        for b in all {
            chaptersMap.removeValue(forKey: b.id.uuidString)
            records.removeValue(forKey: b.id.uuidString)
            storage.deleteBookFiles(for: b.id)
        }
        saveTrash(); saveChapters(); saveRecords()
    }

    func update(_ book: Book) {
        guard let i = books.firstIndex(where: { $0.id == book.id }) else { return }
        books[i] = book
        saveBooks()
    }

    func clearReadingData(for book: Book) {
        records.removeValue(forKey: book.id.uuidString)
        if let i = books.firstIndex(where: { $0.id == book.id }) {
            books[i].progress = 0
            books[i].lastReadAt = nil
            books[i].status = .reading
        }
        saveBooks(); saveRecords()
        BookmarkStore.shared.removeAll(for: book.id)
        NoteStore.shared.removeAll(for: book.id)
        HighlightStore.shared.removeAll(for: book.id)
    }

    func setBookAndChapters(_ book: Book, chapters: [Chapter]) {
        if let i = books.firstIndex(where: { $0.id == book.id }) { books[i] = book }
        chaptersMap[book.id.uuidString] = chapters
        saveBooks(); saveChapters()
    }

    func record(for book: Book) -> ReadingRecord? { records[book.id.uuidString] }

    func saveProgress(_ record: ReadingRecord) {
        records[record.bookId.uuidString] = record
        if let i = books.firstIndex(where: { $0.id == record.bookId }) {
            books[i].progress = record.percent
            books[i].lastReadAt = Date()
            if record.percent >= 0.999 { books[i].status = .finished }
        }
        saveRecords(); saveBooks()
    }

    func toggleFavorite(_ book: Book) {
        guard let i = books.firstIndex(where: { $0.id == book.id }) else { return }
        books[i].isFavorite.toggle()
        saveBooks()
    }

    func setStatus(_ book: Book, _ status: ReadingStatus) {
        guard let i = books.firstIndex(where: { $0.id == book.id }) else { return }
        books[i].status = status
        saveBooks()
    }

    func rename(_ book: Book, to title: String) {
        guard let i = books.firstIndex(where: { $0.id == book.id }) else { return }
        books[i].title = title
        saveBooks()
    }

    var allTags: [String] {
        Array(Set(books.flatMap { $0.tags })).sorted()
    }

    private func saveBooks() { storage.write(books, to: storage.booksFile) }
    private func saveTrash() { storage.write(trash, to: trashFile) }
    private func saveChapters() { storage.write(chaptersMap, to: storage.chaptersFile) }
    private func saveRecords() { storage.write(records, to: storage.progressFile) }
}
