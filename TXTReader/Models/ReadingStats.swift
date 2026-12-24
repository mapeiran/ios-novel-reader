import Foundation

struct DailyReadingStat: Codable, Hashable {
    var seconds: Double = 0
    var pages: Int = 0
    /// 已读字数（新版累计；nil 表示旧数据无字数）
    var words: Int? = nil
}

/// 阅读统计（阅读时长 / 天数 / 翻页数）
struct ReadingStats: Codable {
    var daily: [String: DailyReadingStat] = [:]
    var totalSeconds: Double = 0
    var totalPages: Int = 0
    var openedBookIDs: [String] = []
    /// 每天打开过的书（按时间段统计阅读文档数）
    var dailyBookIDs: [String: [String]]? = nil
}
