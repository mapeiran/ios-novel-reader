import Foundation
import Combine

/// 单本设置（覆盖全局阅读设置）
struct BookSettings: Codable, Hashable {
    var themeKey: String?
    var nightThemeKey: String?
    var overrideTypography: Bool?
    var fontSize: CGFloat?
    var lineSpacing: CGFloat?
    var paragraphSpacing: CGFloat?
    var firstLineIndent: Bool?
    var bionicReading: Bool?
}

final class BookSettingsStore: ObservableObject {
    static let shared = BookSettingsStore()

    @Published private(set) var map: [String: BookSettings] = [:]
    private let storage = Storage()
    private var fileURL: URL { storage.root.appendingPathComponent("book_settings.json") }

    init() {
        map = storage.read([String: BookSettings].self, from: fileURL) ?? [:]
    }

    func settings(for id: UUID) -> BookSettings {
        map[id.uuidString] ?? BookSettings()
    }

    func update(_ id: UUID, _ mutate: (inout BookSettings) -> Void) {
        var s = map[id.uuidString] ?? BookSettings()
        mutate(&s)
        map[id.uuidString] = s
        save()
    }

    func reset(_ id: UUID) {
        map.removeValue(forKey: id.uuidString)
        save()
    }

    private func save() { storage.write(map, to: fileURL) }
}
