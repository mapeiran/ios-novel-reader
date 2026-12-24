import Foundation
import Combine

/// 一次阅读会话（用于阅读轨迹）
struct ReadingSession: Codable, Identifiable, Hashable {
    var id = UUID()
    var bookId: UUID
    var startedAt: Date
    var seconds: Double
    var pages: Int
}

/// 阅读统计（阅读时长 / 天数 / 翻页数）
final class ReadingStatsStore: ObservableObject {
    static let shared = ReadingStatsStore()

    @Published private(set) var stats: ReadingStats
    @Published private(set) var sessions: [ReadingSession] = []
    private let storage = Storage()
    private var sessionStart: Date?
    private var sessionBookId: UUID?
    private var sessionPages = 0
    private var sessionsFile: URL { storage.root.appendingPathComponent("sessions.json") }

    init() {
        stats = storage.read(ReadingStats.self, from: storage.statsFile) ?? ReadingStats()
        sessions = storage.read([ReadingSession].self, from: sessionsFile) ?? []
    }

    func beginSession(bookId: UUID) {
        if sessionStart == nil {
            sessionStart = Date()
            sessionBookId = bookId
            sessionPages = 0
        }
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

        let session = ReadingSession(bookId: sessionBookId ?? UUID(), startedAt: start,
                                     seconds: seconds, pages: sessionPages)
        sessions.append(session)
        if sessions.count > 1000 { sessions.removeFirst(sessions.count - 1000) }
        sessionPages = 0
        storage.write(sessions, to: sessionsFile)
    }

    func addPageTurn() {
        let key = Self.dayKey()
        var d = stats.daily[key] ?? DailyReadingStat()
        d.pages += 1
        stats.daily[key] = d
        stats.totalPages += 1
        sessionPages += 1
        save()
    }

    func addWords(_ n: Int, pageKey: String) {
        guard n > 0 else { return }
        if !pageKey.isEmpty {
            var seen = Set(UserDefaults.standard.stringArray(forKey: "stats.countedPages") ?? [])
            if seen.contains(pageKey) { return }
            seen.insert(pageKey)
            UserDefaults.standard.set(Array(seen), forKey: "stats.countedPages")
        }
        let key = Self.dayKey()
        var d = stats.daily[key] ?? DailyReadingStat()
        d.words = (d.words ?? 0) + n
        stats.daily[key] = d
        save()
    }

    var wordsRead: Int {
        stats.daily.values.reduce(0) { $0 + ($1.words ?? 0) }
    }

    func noteOpened(_ id: UUID) {
        var changed = false
        if !stats.openedBookIDs.contains(id.uuidString) {
            stats.openedBookIDs.append(id.uuidString)
            changed = true
        }
        let key = Self.dayKey()
        var d = stats.dailyBookIDs ?? [:]
        var arr = d[key] ?? []
        if !arr.contains(id.uuidString) {
            arr.append(id.uuidString)
            d[key] = arr
            stats.dailyBookIDs = d
            changed = true
        }
        if changed { save() }
    }

    var todaySeconds: Double { stats.daily[Self.dayKey()]?.seconds ?? 0 }
    var readingDays: Int { stats.daily.filter { $0.value.seconds > 0 }.count }
    var bookCount: Int { stats.openedBookIDs.count }

    func replace(with newStats: ReadingStats) {
        stats = newStats
        save()
    }

    func replaceSessions(_ list: [ReadingSession]) {
        sessions = list
        storage.write(sessions, to: sessionsFile)
    }

    private func save() { storage.write(stats, to: storage.statsFile) }

    static func dayKey(_ date: Date = Date()) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f.string(from: date)
    }
}
