import Foundation

struct BackupBook: Codable {
    var book: Book
    var chapters: [Chapter]
    var text: String
}

struct BackupPayload: Codable {
    var version: Int = 1
    var createdAt: Date = Date()
    var books: [BackupBook]
    var bookmarks: [Bookmark]
    var records: [ReadingRecord]
    var stats: ReadingStats
    var notes: [Note]?
    var sessions: [ReadingSession]?
    var highlights: [Highlight]?
}

/// 备份 / 恢复：包含正文、章节、书签、进度、统计
enum BackupService {
    static func makeBackup(library: LibraryStore) throws -> Data {
        let books = library.books.map { book -> BackupBook in
            let text = (try? String(contentsOfFile: book.filePath, encoding: .utf8)) ?? ""
            return BackupBook(book: book, chapters: library.chapters(for: book), text: text)
        }
        let payload = BackupPayload(books: books,
                                    bookmarks: BookmarkStore.shared.bookmarks,
                                    records: library.allRecords,
                                    stats: ReadingStatsStore.shared.stats,
                                    notes: NoteStore.shared.notes,
                                    sessions: ReadingStatsStore.shared.sessions,
                                    highlights: HighlightStore.shared.highlights)
        return try JSONEncoder().encode(payload)
    }

    static func restore(data: Data, library: LibraryStore) throws {
        let payload = try JSONDecoder().decode(BackupPayload.self, from: data)
        var newBooks: [Book] = []
        var chapterMap: [String: [Chapter]] = [:]
        var recordMap: [String: ReadingRecord] = [:]

        for item in payload.books {
            var book = item.book
            let dest = library.storage.bookFileURL(for: book.id)
            try item.text.write(toFile: dest.path, atomically: true, encoding: .utf8)
            book.filePath = dest.path
            book.chapterCount = item.chapters.count
            newBooks.append(book)
            chapterMap[book.id.uuidString] = item.chapters
        }
        for r in payload.records { recordMap[r.bookId.uuidString] = r }

        library.replaceAll(newBooks, chapterMap: chapterMap, recordMap: recordMap)
        BookmarkStore.shared.replaceAll(payload.bookmarks)
        NoteStore.shared.replaceAll(payload.notes ?? [])
        ReadingStatsStore.shared.replace(with: payload.stats)
        if let sessions = payload.sessions { ReadingStatsStore.shared.replaceSessions(sessions) }
        HighlightStore.shared.replaceAll(payload.highlights ?? [])
    }
}
