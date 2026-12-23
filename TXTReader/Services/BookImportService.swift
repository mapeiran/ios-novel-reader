import Foundation

enum ImportError: LocalizedError {
    case empty
    case decodeFailed
    case copyFailed

    var errorDescription: String? {
        switch self {
        case .empty: return "文件内容为空"
        case .decodeFailed: return "无法识别文本编码"
        case .copyFailed: return "无法读取所选文件"
        }
    }
}

/// TXT 导入：复制进沙盒 → 识别编码 → 统一 UTF-8 → 分章
final class BookImportService {
    private let storage: Storage

    init(storage: Storage) { self.storage = storage }

    func importTXT(from url: URL) async throws -> (Book, [Chapter]) {
        let storage = self.storage
        return try await Task.detached(priority: .userInitiated) {
            try Self.importTXTSync(from: url, storage: storage)
        }.value
    }

    static func importTXTSync(from url: URL, storage: Storage) throws -> (Book, [Chapter]) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        let id = UUID()
        let dest = storage.bookFileURL(for: id)
        try? FileManager.default.removeItem(at: dest)
        do {
            try FileManager.default.copyItem(at: url, to: dest)
        } catch {
            guard let data = try? Data(contentsOf: url) else { throw ImportError.copyFailed }
            try data.write(to: dest, options: .atomic)
        }

        let data = try Data(contentsOf: dest)
        guard let decoded = EncodingDetector.decodeBest(data) else { throw ImportError.decodeFailed }
        guard decoded.text.contains(where: { !$0.isWhitespace }) else { throw ImportError.empty }
        try? decoded.text.data(using: .utf8)?.write(to: dest, options: .atomic)

        let chapters = ChapterParser.parse(text: decoded.text)
        var book = Book(title: url.deletingPathExtension().lastPathComponent, filePath: dest.path)
        book.encoding = decoded.encoding
        book.fileSize = Int64(data.count)
        book.totalChars = (decoded.text as NSString).length
        book.chapterCount = chapters.count
        return (book, chapters)
    }

    static func importText(_ text: String, title: String, storage: Storage) throws -> (Book, [Chapter]) {
        let normalized = EncodingDetector.normalize(text)
        guard normalized.contains(where: { !$0.isWhitespace }) else { throw ImportError.empty }

        let id = UUID()
        let dest = storage.bookFileURL(for: id)
        try normalized.data(using: .utf8)?.write(to: dest, options: .atomic)

        let chapters = ChapterParser.parse(text: normalized)
        var book = Book(title: title, filePath: dest.path)
        book.encoding = "UTF-8"
        book.fileSize = Int64(normalized.utf8.count)
        book.totalChars = (normalized as NSString).length
        book.chapterCount = chapters.count
        return (book, chapters)
    }
}
