import Foundation
import Combine

/// 阅读统计（阅读时长 / 天数 / 翻页数）
final class ReadingStatsStore: ObservableObject {
    static let shared = ReadingStatsStore()

    @Published private(set) var stats: ReadingStats
    private let storage = Storage()
    private var sessionStart: Date?

    init() {
        stats = storage.read(ReadingStats.self, from: storage.statsFile) ?? ReadingStats()
    }

    func beginSession() {
        if sessionStart == nil { sessionStart = Date() }
    }

    func endSession() {
        guard let start = sessionStart else { return }
        sessionStart = nil
        let seconds = Date().timeIntervalSince(start)
        guard seconds > 1 else { return }
        let key = Self.dayKey()
        var d = stats.daily[key] ?? DailyReadingStat()
        d.seconds += seconds
        stats.daily[key] = d
        stats.totalSeconds += seconds
        save()
    }

    func addPageTurn() {
        let key = Self.dayKey()
        var d = stats.daily[key] ?? DailyReadingStat()
        d.pages += 1
        stats.daily[key] = d
        stats.totalPages += 1
        save()
    }

    func noteOpened(_ id: UUID) {
        if !stats.openedBookIDs.contains(id.uuidString) {
            stats.openedBookIDs.append(id.uuidString)
            save()
        }
    }

    var todaySeconds: Double { stats.daily[Self.dayKey()]?.seconds ?? 0 }
    var readingDays: Int { stats.daily.filter { $0.value.seconds > 0 }.count }
    var bookCount: Int { stats.openedBookIDs.count }

    func replace(with newStats: ReadingStats) {
        stats = newStats
        save()
    }

    private func save() { storage.write(stats, to: storage.statsFile) }

    static func dayKey(_ date: Date = Date()) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f.string(from: date)
    }
}
