import Foundation

/// 划线 / 高亮批注（基于字符偏移）
struct Highlight: Codable, Identifiable, Hashable {
    var id = UUID()
    var bookId: UUID
    var chapterIndex: Int
    /// 全文字符偏移
    var charOffset: Int
    var length: Int
    var colorHex: String
    var quote: String
    var note: String
    var createdAt: Date = Date()
}
