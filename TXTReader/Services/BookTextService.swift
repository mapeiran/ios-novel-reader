import Foundation
import CryptoKit

enum BookTextError: LocalizedError {
    case noBook
    case invalidRange
    case empty

    var errorDescription: String? {
        switch self {
        case .noBook: return "找不到书"
        case .invalidRange: return "章节范围无效"
        case .empty: return "内容为空"
        }
    }
}

/// TXT 文本工具：整本读写 / 章节编辑 / 合并 / 拆分
enum BookTextService {

    static func contentHash(_ text: String) -> String {
        let digest = SHA256.hash(data: Data(text.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    static func fullText(of book: Book) -> String {
        (try? String(contentsOfFile: book.filePath, encoding: .utf8)) ?? ""
    }

    static func chapterText(of book: Book, at index: Int, chapters: [Chapter]) -> String {
        guard chapters.indices.contains(index) else { return "" }
        let ch = chapters[index]
        let ns = fullText(of: book) as NSString
        let start = min(max(0, ch.start), ns.length)
        let end = min(max(start, ch.end), ns.length)
        return ns.substring(with: NSRange(location: start, length: end - start))
    }

    @discardableResult
    static func saveFullText(_ text: String, for book: Book, library: LibraryStore) throws -> (Book, [Chapter]) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw BookTextError.empty }
        try text.write(toFile: book.filePath, atomically: true, encoding: .utf8)
        let chapters = ChapterParser.parse(text: text)
        var updated = book
        updated.totalChars = (text as NSString).length
        updated.fileSize = Int64(text.utf8.count)
        updated.chapterCount = chapters.count
        library.setBookAndChapters(updated, chapters: chapters)
        return (updated, chapters)
    }

    @discardableResult
    static func saveChapterEdit(_ book: Book, chapterIndex: Int, newText: String,
                                library: LibraryStore) throws -> (Book, [Chapter]) {
        let chapters = library.chapters(for: book)
        guard chapters.indices.contains(chapterIndex) else { throw BookTextError.invalidRange }
        let ch = chapters[chapterIndex]
        let ns = fullText(of: book) as NSString
        guard ch.start >= 0, ch.end >= ch.start, ch.end <= ns.length else { throw BookTextError.invalidRange }
        let newFull = ns.replacingCharacters(in: NSRange(location: ch.start, length: ch.end - ch.start), with: newText)
        return try saveFullText(newFull, for: book, library: library)
    }

    @discardableResult
    static func merge(_ books: [Book], title: String, library: LibraryStore) throws -> (Book, [Chapter]) {
        guard !books.isEmpty else { throw BookTextError.noBook }
        var full = ""
        var chapters: [Chapter] = []

        for b in books {
            let chs = library.chapters(for: b)
            let ns = fullText(of: b) as NSString
            if chs.isEmpty {
                let text = ns as String
                guard !text.isEmpty else { continue }
                let s = (full as NSString).length
                full += text + (text.hasSuffix("\n") ? "" : "\n")
                chapters.append(Chapter(index: chapters.count, title: b.title,
                                        start: s, end: s + (text as NSString).length))
                continue
            }
            for c in chs {
                let start = min(max(0, c.start), ns.length)
                let end = min(max(start, c.end), ns.length)
                let chunk = ns.substring(with: NSRange(location: start, length: end - start))
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if chunk.isEmpty { continue }
                let s = (full as NSString).length
                full += chunk + "\n"
                chapters.append(Chapter(index: chapters.count, title: c.title,
                                        start: s, end: s + (chunk as NSString).length))
            }
        }
        guard !full.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw BookTextError.empty }

        let id = UUID()
        let dest = library.storage.bookFileURL(for: id)
        try full.write(toFile: dest.path, atomically: true, encoding: .utf8)

        var merged = Book(title: title.isEmpty ? "合并书籍" : title, filePath: dest.path)
        merged.author = books.first?.author
        merged.encoding = "UTF-8"
        merged.fileSize = Int64(full.utf8.count)
        merged.totalChars = (full as NSString).length
        merged.chapterCount = chapters.count
        merged.coverData = books.first?.coverData
        library.add(merged, chapters: chapters)
        return (merged, chapters)
    }

    @discardableResult
    static func split(_ book: Book, from: Int, to: Int, title: String,
                      library: LibraryStore) throws -> (Book, [Chapter]) {
        let chapters = library.chapters(for: book)
        guard chapters.indices.contains(from), chapters.indices.contains(to), from <= to else {
            throw BookTextError.invalidRange
        }
        let ns = fullText(of: book) as NSString
        let start = min(max(0, chapters[from].start), ns.length)
        let end = min(max(start, chapters[to].end), ns.length)
        let partText = ns.substring(with: NSRange(location: start, length: end - start))
        guard !partText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw BookTextError.empty }

        let id = UUID()
        let dest = library.storage.bookFileURL(for: id)
        try partText.write(toFile: dest.path, atomically: true, encoding: .utf8)

        var parts = ChapterParser.parse(text: partText)
        if parts.isEmpty {
            parts = [Chapter(index: 0, title: "全文", start: 0, end: (partText as NSString).length)]
        }

        var nb = Book(title: title.isEmpty ? "\(book.title)（\(from + 1)-\(to + 1)）" : title, filePath: dest.path)
        nb.author = book.author
        nb.encoding = "UTF-8"
        nb.fileSize = Int64(partText.utf8.count)
        nb.totalChars = (partText as NSString).length
        nb.chapterCount = parts.count
        nb.coverData = book.coverData
        library.add(nb, chapters: parts)
        return (nb, parts)
    }
}
