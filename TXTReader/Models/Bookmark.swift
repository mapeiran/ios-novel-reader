import Foundation

/// 书签
struct Bookmark: Codable, Identifiable, Hashable {
    var id = UUID()
    var bookId: UUID
    var chapterIndex: Int
    var charOffset: Int
    var excerpt: String
    var createdAt: Date = Date()
}
