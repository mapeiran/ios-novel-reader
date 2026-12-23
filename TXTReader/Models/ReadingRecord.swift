import Foundation

/// 阅读进度
struct ReadingRecord: Codable {
    var bookId: UUID
    var chapterIndex: Int
    var pageIndex: Int
    /// 全文字符偏移（重排后优先用它定位）
    var charOffset: Int
    var percent: Double
    var updatedAt: Date = Date()
}
