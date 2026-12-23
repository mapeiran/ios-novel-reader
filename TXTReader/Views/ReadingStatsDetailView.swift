import SwiftUI

/// 阅读统计详情：月度日历 / 月度汇总 / 阅读速度
struct ReadingStatsDetailView: View {
    @Environment(\.appPalette) private var palette
    @ObservedObject var store = ReadingStatsStore.shared
    @State private var month = Date()

    private let calendar = Calendar.current
    private let weekdays = ["日", "一", "二", "三", "四", "五", "六"]

    var body: some View {
        List {
            Section {
                HStack {
                    Button { shiftMonth(-1) } label: { Image(systemName: "chevron.left") }
                    Spacer()
                    Text(monthTitle).font(.headline)
                    Spacer()
                    Button { shiftMonth(1) } label: { Image(systemName: "chevron.right") }
                }
                .buttonStyle(.borderless)

                HStack(spacing: 12) {
                    stat("本月时长", duration(monthSeconds))
                    stat("阅读天数", "\(monthDaysRead) 天")
                }
                HStack(spacing: 12) {
                    stat("翻页数", "\(monthPages)")
                    stat("阅读速度", speedText)
                }
            }

            Section("阅读日历") {
                HStack(spacing: 0) {
                    ForEach(weekdays, id: \.self) { w in
                        Text(w).font(.caption2).foregroundColor(.secondary)
                            .frame(maxWidth: .infinity)
                    }
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                    ForEach(0..<leadingBlanks, id: \.self) { _ in
                        Color.clear.frame(height: 34)
                    }
                    ForEach(monthDays, id: \.self) { day in
                        dayCell(day)
                    }
                }
            }

            Section("本周") {
                statRow("本周时长", duration(weekSeconds))
                statRow("本周天数", "\(weekDaysRead) 天")
                statRow("本周翻页", "\(weekPages) 次")
            }

            Section("阅读效率") {
                statRow("平均每页用时", avgPageTimeText)
                statRow("阅读速度", overallSpeedText)
            }

            Section("全部") {
                statRow("总阅读时长", duration(store.stats.totalSeconds))
                statRow("累计阅读天数", "\(store.readingDays) 天")
                statRow("累计翻页", "\(store.stats.totalPages) 次")
                statRow("阅读书籍", "\(store.bookCount) 本")
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("阅读统计")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - 月份

    private var monthTitle: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年 M月"
        return f.string(from: month)
    }

    private func shiftMonth(_ delta: Int) {
        if let next = calendar.date(byAdding: .month, value: delta, to: month) {
            month = next
        }
    }

    private var monthDays: [Date] {
        guard let range = calendar.range(of: .day, in: .month, for: month) else { return [] }
        let comps = calendar.dateComponents([.year, .month], from: month)
        return range.compactMap { day -> Date? in
            var c = comps
            c.day = day
            return calendar.date(from: c)
        }
    }

    private var leadingBlanks: Int {
        guard let first = monthDays.first else { return 0 }
        return (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
    }

    private var monthKeys: [String] { monthDays.map { ReadingStatsStore.dayKey($0) } }
    private var monthStats: [DailyReadingStat] {
        monthKeys.compactMap { store.stats.daily[$0] }
    }
    private var monthSeconds: Double { monthStats.reduce(0) { $0 + $1.seconds } }
    private var monthPages: Int { monthStats.reduce(0) { $0 + $1.pages } }
    private var monthDaysRead: Int { monthStats.filter { $0.seconds > 0 }.count }

    private var weekKeys: [String] {
        let cal = Calendar.current
        let today = Date()
        return (0...6).compactMap { offset in
            cal.date(byAdding: .day, value: -offset, to: today).map { ReadingStatsStore.dayKey($0) }
        }
    }

    private var weekSeconds: Double {
        weekKeys.compactMap { store.stats.daily[$0]?.seconds }.reduce(0, +)
    }

    private var weekPages: Int {
        weekKeys.compactMap { store.stats.daily[$0]?.pages }.reduce(0, +)
    }

    private var weekDaysRead: Int {
        weekKeys.compactMap { store.stats.daily[$0] }.filter { $0.seconds > 0 }.count
    }

    private var avgPageTimeText: String {
        guard store.stats.totalPages > 0 else { return "—" }
        let secs = store.stats.totalSeconds / Double(store.stats.totalPages)
        return String(format: "%.1f 秒/页", secs)
    }

    private var overallSpeedText: String {
        guard store.stats.totalSeconds > 60 else { return "—" }
        return String(format: "%.1f 页/分", Double(store.stats.totalPages) / (store.stats.totalSeconds / 60))
    }

    private var speedText: String {
        guard monthSeconds > 60 else { return "—" }
        let perMinute = Double(monthPages) / (monthSeconds / 60)
        return String(format: "%.1f 页/分", perMinute)
    }

    private func dayCell(_ day: Date) -> some View {
        let s = store.stats.daily[ReadingStatsStore.dayKey(day)]?.seconds ?? 0
        return Text("\(calendar.component(.day, from: day))")
            .font(.caption)
            .frame(maxWidth: .infinity, minHeight: 34)
            .background(cellColor(s), in: RoundedRectangle(cornerRadius: 6))
            .foregroundColor(s > 0 ? .white : .secondary)
    }

    private func cellColor(_ seconds: Double) -> Color {
        if seconds <= 0 { return Color(.secondarySystemBackground) }
        let t = min(1, seconds / 3600)
        return Color.accentColor.opacity(0.25 + 0.75 * t)
    }

    // MARK: - 小组件

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundColor(.secondary)
            Text(value).font(.title3).fontWeight(.semibold)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
    }

    private func statRow(_ title: String, _ value: String) -> some View {
        HStack { Text(title); Spacer(); Text(value).foregroundColor(.secondary) }
    }

    private func duration(_ seconds: Double) -> String {
        let mins = Int(seconds) / 60
        if mins < 60 { return "\(mins) 分钟" }
        return "\(mins / 60) 小时 \(mins % 60) 分"
    }
}
