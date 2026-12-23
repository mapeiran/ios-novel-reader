import Foundation

/// 章节（start/end 为 UTF-16 偏移）
struct Chapter: Codable, Hashable, Identifiable {
    var index: Int
    var title: String
    var start: Int
    var end: Int

    var id: Int { index }
}
