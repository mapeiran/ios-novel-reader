import Foundation

/// 本地 JSON 存根（书 / 章节 / 进度 / 书签 / 统计）
final class Storage {
    let root: URL
    let booksDirectory: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(root custom: URL? = nil) {
        if let custom {
            root = custom
        } else {
            let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            root = base.appendingPathComponent("TXTReader", isDirectory: true)
        }
        booksDirectory = root.appendingPathComponent("Books", isDirectory: true)
        try? FileManager.default.createDirectory(at: booksDirectory, withIntermediateDirectories: true)
        encoder.outputFormatting = [.prettyPrinted]
    }

    var booksFile: URL { root.appendingPathComponent("books.json") }
    var chaptersFile: URL { root.appendingPathComponent("chapters.json") }
    var progressFile: URL { root.appendingPathComponent("progress.json") }
    var bookmarksFile: URL { root.appendingPathComponent("bookmarks.json") }
    var statsFile: URL { root.appendingPathComponent("stats.json") }
    var notesFile: URL { root.appendingPathComponent("notes.json") }

    func read<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? decoder.decode(T.self, from: data)
    }

    func write<T: Encodable>(_ value: T, to url: URL) {
        guard let data = try? encoder.encode(value) else { return }
        try? data.write(to: url, options: .atomic)
    }

    func bookFileURL(for id: UUID) -> URL {
        booksDirectory.appendingPathComponent("\(id.uuidString).txt")
    }

    func deleteBookFiles(for id: UUID) {
        try? FileManager.default.removeItem(at: bookFileURL(for: id))
    }
}
