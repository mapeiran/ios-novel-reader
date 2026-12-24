import Foundation

/// 记录每本书的导入来源（用于「书库 → 文件」的分类计数）
final class ImportSourceStore {
    static let shared = ImportSourceStore()
    private let key = "importSourceMap"

    private var map: [String: String] {
        get { (UserDefaults.standard.dictionary(forKey: key) as? [String: String]) ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }

    func mark(bookID: UUID, source: String) {
        var m = map
        m[bookID.uuidString] = source
        map = m
    }

    func count(_ source: String) -> Int {
        map.values.filter { $0 == source }.count
    }

    func bookIDs(_ source: String) -> Set<String> {
        Set(map.filter { $0.value == source }.keys)
    }
}
