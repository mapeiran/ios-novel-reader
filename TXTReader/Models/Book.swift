import Foundation

/// 阅读状态（参考 Readingo：在读 / 读完 / 弃文）
enum ReadingStatus: String, Codable, CaseIterable, Identifiable {
    case reading = "在读"
    case finished = "读完"
    case abandoned = "弃文"
    var id: String { rawValue }
}

/// 一本书 = 沙盒内的一份 TXT 正文
struct Book: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String
    var author: String?
    /// 沙盒内正文路径（UTF-8）
    var filePath: String
    var encoding: String = "UTF-8"
    var fileSize: Int64 = 0
    var totalChars: Int = 0
    var chapterCount: Int = 0
    /// 用哪套章节规则（ChapterRule 数组索引）
    var chapterRuleIndex: Int?
    var addedAt: Date = Date()
    var lastReadAt: Date?
    /// 0~1
    var progress: Double = 0
    var status: ReadingStatus = .reading
    var tags: [String] = []
    var isFavorite: Bool = false
    /// 书籍封面（可选）
    var coverData: Data?
    /// 书评（可选）
    var review: String?
    /// 简介（可选）
    var summary: String?
    /// 评分 1–5（可选）
    var rating: Int?
    /// 分类文件夹（可选）
    var folder: String?
    /// 书架置顶（可选，nil = false）
    var pinned: Bool?
    /// 漫画书（zip 图片）
    var isComic: Bool?
    /// 角色高亮配置（可选）
    var roles: [BookRole]?
    /// 书架分类 id（可选）
    var categoryID: UUID?
}