import Foundation

struct DailyReadingStat: Codable, Hashable {
    var seconds: Double = 0
    var pages: Int = 0
}

/// 阅读统计（阅读时长 / 天数 / 翻页数）
struct ReadingStats: Codable {
    var daily: [String: DailyReadingStat] = [:]
    var totalSeconds: Double = 0
    var totalPages: Int = 0
    var openedBookIDs: [String] = []
}
