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

        let wantManual = UserDefaults.standard.string(forKey: "reader.chapterGenerateStrategy") == "手动"
        let chapters = wantManual
            ? [Chapter(index: 0, title: "全文", start: 0, end: (decoded.text as NSString).length)]
            : ChapterParser.parse(text: decoded.text)
        var book = Book(title: url.deletingPathExtension().lastPathComponent, filePath: dest.path)
        book.encoding = decoded.encoding
        book.fileSize = Int64(data.count)
        book.totalChars = (decoded.text as NSString).length
        book.chapterCount = chapters.count
        return (book, chapters)
    }


    func importFile(from url: URL) async throws -> (Book, [Chapter]) {
        let ext = url.pathExtension.lowercased()
        if ext == "epub" { return try await importEPUB(from: url) }
        if ["html", "htm", "xhtml"].contains(ext) { return try await importHTML(from: url) }
        if ext == "docx" { return try await importDOCX(from: url) }
        if ext == "md" || ext == "markdown" { return try await importMarkdown(from: url) }
        if ext == "rtf" { return try await importRTF(from: url) }
        if ext == "fb2" { return try await importFB2(from: url) }
        return try await importTXT(from: url)
    }

    func importDOCX(from url: URL) async throws -> (Book, [Chapter]) {
        let storage = self.storage
        return try await Task.detached(priority: .userInitiated) {
            try Self.importDOCXSync(from: url, storage: storage)
        }.value
    }

    static func importDOCXSync(from url: URL, storage: Storage) throws -> (Book, [Chapter]) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        let data = try Data(contentsOf: url)
        let parsed = try DocxParser.parse(data: data)
        let title = (parsed.title?.isEmpty == false ? parsed.title! : url.deletingPathExtension().lastPathComponent)

        var (book, chapters) = try importText(parsed.text, title: title, storage: storage)
        if let author = parsed.author, !author.isEmpty { book.author = author }
        return (book, chapters)
    }

    func importHTML(from url: URL) async throws -> (Book, [Chapter]) {
        let storage = self.storage
        return try await Task.detached(priority: .userInitiated) {
            try Self.importHTMLSync(from: url, storage: storage)
        }.value
    }

    static func importHTMLSync(from url: URL, storage: Storage) throws -> (Book, [Chapter]) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        let data = try Data(contentsOf: url)
        guard let html = EpubParser.decodeHTML(data) else { throw ImportError.decodeFailed }
        let title = EpubParser.htmlDocumentTitle(html) ?? url.deletingPathExtension().lastPathComponent
        let author = EpubParser.htmlMetaAuthor(html)

        let sections = EpubParser.htmlHeadingSections(html)
        if sections.count >= 2 {
            return try buildFromSections(sections, title: title, author: author, storage: storage)
        }
        let text = EpubParser.htmlToText(html)
        guard !text.isEmpty else { throw ImportError.empty }
        var (book, chapters) = try importText(text, title: title, storage: storage)
        book.author = author
        return (book, chapters)
    }


    func importEPUB(from url: URL) async throws -> (Book, [Chapter]) {
        let storage = self.storage
        return try await Task.detached(priority: .userInitiated) {
            try Self.importEPUBSync(from: url, storage: storage)
        }.value
    }

    static func importEPUBSync(from url: URL, storage: Storage) throws -> (Book, [Chapter]) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        let data = try Data(contentsOf: url)
        let epub = try EpubParser.parse(data: data)

        let id = UUID()
        let dest = storage.bookFileURL(for: id)

        var fullText = ""
        var chapters: [Chapter] = []
        for (i, ch) in epub.chapters.enumerated() {
            let body = ch.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if body.isEmpty { continue }
            let cleanTitle = ch.title.trimmingCharacters(in: .whitespacesAndNewlines)
            let title = cleanTitle.isEmpty ? "第 \(i + 1) 章" : cleanTitle
            let chunk = title + "\n" + body
            let start = (fullText as NSString).length
            fullText += chunk + "\n"
            let end = start + (chunk as NSString).length
            chapters.append(Chapter(index: chapters.count, title: title, start: start, end: end))
        }
        guard !chapters.isEmpty else { throw ImportError.empty }

        try fullText.data(using: .utf8)?.write(to: dest, options: .atomic)

        let title = epub.title.isEmpty ? url.deletingPathExtension().lastPathComponent : epub.title
        var book = Book(title: title, filePath: dest.path)
        book.author = epub.author
        book.encoding = "UTF-8"
        book.fileSize = Int64(fullText.utf8.count)
        book.totalChars = (fullText as NSString).length
        book.chapterCount = chapters.count
        book.coverData = epub.coverData
        return (book, chapters)
    }


    static func importFileSync(from url: URL, storage: Storage) throws -> (Book, [Chapter]) {
        let ext = url.pathExtension.lowercased()
        if ext == "epub" { return try importEPUBSync(from: url, storage: storage) }
        if ["html", "htm", "xhtml"].contains(ext) { return try importHTMLSync(from: url, storage: storage) }
        if ext == "docx" { return try importDOCXSync(from: url, storage: storage) }
        if ext == "md" || ext == "markdown" { return try importMarkdownSync(from: url, storage: storage) }
        if ext == "rtf" { return try importRTFSync(from: url, storage: storage) }
        if ext == "fb2" { return try importFB2Sync(from: url, storage: storage) }
        return try importTXTSync(from: url, storage: storage)
    }

    func importZip(from url: URL, password: String? = nil) async throws -> [(Book, [Chapter])] {
        let storage = self.storage
        return try await Task.detached(priority: .userInitiated) {
            try Self.importZipSync(from: url, storage: storage, password: password)
        }.value
    }

    static func importZipSync(from url: URL, storage: Storage, password: String? = nil) throws -> [(Book, [Chapter])] {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        let data = try Data(contentsOf: url)
        let zip = try ZipReader(data: data)
        if zip.hasEncryptedEntries && (password ?? "").isEmpty { throw ZipError.passwordRequired }
        let fm = FileManager.default
        let tmpDir = fm.temporaryDirectory.appendingPathComponent("zip-import-" + UUID().uuidString)
        try? fm.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmpDir) }

        var results: [(Book, [Chapter])] = []
        for name in zip.names {
            let lower = name.lowercased()
            if name.hasPrefix("__MACOSX") || name.contains("/.") { continue }
            let ext = (name as NSString).pathExtension.lowercased()
            guard ["txt", "epub", "html", "htm", "xhtml", "docx", "md", "markdown", "rtf", "fb2"].contains(ext) else { continue }
            guard let entry = zip.data(for: name, password: password), !entry.isEmpty else { continue }
            let tmp = tmpDir.appendingPathComponent((name as NSString).lastPathComponent)
            try? entry.write(to: tmp, options: .atomic)
            if let pair = try? importFileSync(from: tmp, storage: storage) {
                results.append(pair)
            }
        }
        if results.isEmpty && zip.hasEncryptedEntries && !(password ?? "").isEmpty {
            throw ZipError.badPassword
        }
        if results.isEmpty {
            // 只有图片 → 漫画书
            let imageNames = zip.names.filter { name in
                let ext = (name as NSString).pathExtension.lowercased()
                return ["jpg", "jpeg", "png", "webp", "gif"].contains(ext)
                    && !name.hasPrefix("__MACOSX") && !name.contains("/.")
            }.sorted()
            if !imageNames.isEmpty {
                if let firstData = zip.data(for: imageNames[0]) {
                    let id = UUID()
                    let dest = storage.bookFileURL(for: id)
                    try? data.write(to: dest, options: .atomic)
                    var book = Book(title: url.deletingPathExtension().lastPathComponent, filePath: dest.path)
                    book.chapterCount = imageNames.count
                    book.totalChars = 0
                    book.isComic = true
                    book.coverData = firstData
                    results.append((book, []))
                }
            }
        }
        return results
    }

    // MARK: - Markdown / RTF / FB2

    func importMarkdown(from url: URL) async throws -> (Book, [Chapter]) {
        let storage = self.storage
        return try await Task.detached(priority: .userInitiated) {
            try Self.importMarkdownSync(from: url, storage: storage)
        }.value
    }

    static func importMarkdownSync(from url: URL, storage: Storage) throws -> (Book, [Chapter]) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        let data = try Data(contentsOf: url)
        guard let decoded = EncodingDetector.decodeBest(data) else { throw ImportError.decodeFailed }
        let title = url.deletingPathExtension().lastPathComponent
        let sections = ExtraFormatParsers.markdownSections(decoded.text)
        if sections.count >= 2 {
            return try buildFromSections(sections, title: title, author: nil, storage: storage)
        }
        return try importText(ExtraFormatParsers.markdownPlain(decoded.text), title: title, storage: storage)
    }

    func importRTF(from url: URL) async throws -> (Book, [Chapter]) {
        let storage = self.storage
        return try await Task.detached(priority: .userInitiated) {
            try Self.importRTFSync(from: url, storage: storage)
        }.value
    }

    static func importRTFSync(from url: URL, storage: Storage) throws -> (Book, [Chapter]) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        let data = try Data(contentsOf: url)
        guard let text = ExtraFormatParsers.rtfText(data: data), !text.isEmpty else { throw ImportError.decodeFailed }
        return try importText(text, title: url.deletingPathExtension().lastPathComponent, storage: storage)
    }

    func importFB2(from url: URL) async throws -> (Book, [Chapter]) {
        let storage = self.storage
        return try await Task.detached(priority: .userInitiated) {
            try Self.importFB2Sync(from: url, storage: storage)
        }.value
    }

    static func importFB2Sync(from url: URL, storage: Storage) throws -> (Book, [Chapter]) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        let data = try Data(contentsOf: url)
        guard let decoded = EncodingDetector.decodeBest(data) else { throw ImportError.decodeFailed }
        let text = ExtraFormatParsers.fb2Text(decoded.text)
        guard !text.isEmpty else { throw ImportError.empty }
        return try importText(text, title: url.deletingPathExtension().lastPathComponent, storage: storage)
    }

    /// 按 (章节标题, 正文) 组装完整书（HTML / Markdown 的分章路径）
    static func buildFromSections(_ sections: [(title: String, body: String)], title: String,
                                  author: String?, storage: Storage) throws -> (Book, [Chapter]) {
        var fullText = ""
        var chapters: [Chapter] = []
        for (i, sec) in sections.enumerated() {
            let body = sec.body.trimmingCharacters(in: .whitespacesAndNewlines)
            if body.isEmpty { continue }
            let t = sec.title.trimmingCharacters(in: .whitespacesAndNewlines)
            let chapterTitle = t.isEmpty ? "第 \(i + 1) 章" : t
            let chunk = chapterTitle + "\n" + body
            let start = (fullText as NSString).length
            fullText += chunk + "\n"
            let end = start + (chunk as NSString).length
            chapters.append(Chapter(index: chapters.count, title: chapterTitle, start: start, end: end))
        }
        guard !chapters.isEmpty else { throw ImportError.empty }

        let id = UUID()
        let dest = storage.bookFileURL(for: id)
        try fullText.data(using: .utf8)?.write(to: dest, options: .atomic)

        var book = Book(title: title, filePath: dest.path)
        book.author = author
        book.encoding = "UTF-8"
        book.fileSize = Int64(fullText.utf8.count)
        book.totalChars = (fullText as NSString).length
        book.chapterCount = chapters.count
        return (book, chapters)
    }

    static func importText(_ text: String, title: String, storage: Storage) throws -> (Book, [Chapter]) {
        let normalized = EncodingDetector.normalize(text)
        guard normalized.contains(where: { !$0.isWhitespace }) else { throw ImportError.empty }

        let id = UUID()
        let dest = storage.bookFileURL(for: id)
        try normalized.data(using: .utf8)?.write(to: dest, options: .atomic)

        let wantManual = UserDefaults.standard.string(forKey: "reader.chapterGenerateStrategy") == "手动"
        let chapters = wantManual
            ? [Chapter(index: 0, title: "全文", start: 0, end: (normalized as NSString).length)]
            : ChapterParser.parse(text: normalized)
        var book = Book(title: title, filePath: dest.path)
        book.encoding = "UTF-8"
        book.fileSize = Int64(normalized.utf8.count)
        book.totalChars = (normalized as NSString).length
        book.chapterCount = chapters.count
        return (book, chapters)
    }
}
