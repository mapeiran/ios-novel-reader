import Foundation
import Combine

/// 自定义阅读主题（导入的 reader_themes JSON）+ 主题管理
final class ReaderThemeStore: ObservableObject {
    static let shared = ReaderThemeStore()

    @Published private(set) var customThemes: [ReaderTheme] = []
    private let storage = Storage()
    private var fileURL: URL { storage.root.appendingPathComponent("custom_themes.json") }

    init() {
        if let data = try? Data(contentsOf: fileURL),
           let list = try? JSONDecoder().decode([ReaderTheme].self, from: data) {
            customThemes = list
        }
    }

    var all: [ReaderTheme] { ReaderTheme.all + customThemes }

    func theme(for key: String) -> ReaderTheme {
        all.first { $0.key == key } ?? ReaderTheme.all.first ?? ReaderTheme.fallback
    }

    func importThemes(from data: Data) throws -> Int {
        var incoming: [ReaderTheme] = []
        if let list = try? JSONDecoder().decode([ReaderTheme].self, from: data) {
            incoming = list
        } else if let single = try? JSONDecoder().decode(ReaderTheme.self, from: data) {
            incoming = [single]
        } else {
            throw NSError(domain: "ThemeImport", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "不是有效的阅读主题 JSON"])
        }
        guard !incoming.isEmpty else { throw NSError(domain: "ThemeImport", code: 2,
                                                     userInfo: [NSLocalizedDescriptionKey: "主题为空"]) }

        var added = 0
        for var theme in incoming {
            if all.contains(where: { $0.key == theme.key }) {
                theme.key = theme.key + "-custom-" + String(Int(Date().timeIntervalSince1970 * 1000))
            }
            customThemes.append(theme)
            added += 1
        }
        save()
        return added
    }

    func upsert(_ theme: ReaderTheme) {
        if let i = customThemes.firstIndex(where: { $0.key == theme.key }) {
            customThemes[i] = theme
        } else {
            customThemes.append(theme)
        }
        save()
    }

    func duplicate(_ theme: ReaderTheme) -> ReaderTheme {
        var t = theme
        t.key = theme.key + "-copy-" + String(Int(Date().timeIntervalSince1970 * 1000))
        t.title = theme.title + " 副本"
        customThemes.append(t)
        save()
        return t
    }

    func remove(_ theme: ReaderTheme) {
        customThemes.removeAll { $0.key == theme.key }
        save()
    }

    func exportData(for theme: ReaderTheme) -> Data? {
        try? JSONEncoder().encode([theme])
    }

    private func save() {
        if let data = try? JSONEncoder().encode(customThemes) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}

/// 书架头图（一张图片，存 Documents/TXTReader/shelf_header.jpg）
final class ShelfHeaderStore: ObservableObject {
    static let shared = ShelfHeaderStore()

    @Published private(set) var imageData: Data?
    private let storage = Storage()
    private var fileURL: URL { storage.root.appendingPathComponent("shelf_header.jpg") }

    init() {
        imageData = try? Data(contentsOf: fileURL)
    }

    func setImage(_ data: Data) {
        imageData = data
        try? data.write(to: fileURL, options: .atomic)
    }

    func clear() {
        imageData = nil
        try? FileManager.default.removeItem(at: fileURL)
    }
}
