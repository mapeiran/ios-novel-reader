import SwiftUI

enum StatsPeriod: String, CaseIterable, Identifiable {
    case total = "总"
    case day = "日"
    case week = "周"
    case month = "月"
    case year = "年"
    var id: String { rawValue }
}

/// Readingo 「统计」页
struct ReadingoStatsView: View {
    @Environment(\.appPalette) private var palette
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var settings: ReaderSettings
    @ObservedObject private var store = ReadingStatsStore.shared
    @State private var period: StatsPeriod = .total
    @State private var dayOffset = 0

    private let calendar = Calendar.current

    private var approximateWords: Int {
        library.books.reduce(0) { $0 + Int(Double($1.totalChars) * max(0, min(1, $1.progress))) }
    }

    private var trackedWords: Int { store.stats.daily.values.reduce(0) { $0 + ($1.words ?? 0) } }

    private var totalWords: Int { trackedWords > 0 ? trackedWords : approximateWords }

    private var calendarWeekKeys: [String] {
        let comps = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: Date())
        let start = calendar.date(from: comps) ?? Date()
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }.map { ReadingStatsStore.dayKey($0) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("统计")
                        .font(.system(size: settings.topBarStyle == "传统样式" ? 20 : 34, weight: .bold))
                        .foregroundColor(palette.textPrimary)
                        .padding(.top, 4)

                    periodPicker
                    if period == .total {
                        totalContent
                    } else {
                        rangeContent
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
            }
            .background(palette.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var periodPicker: some View {
        HStack(spacing: 0) {
            ForEach(StatsPeriod.allCases) { p in
                Button { period = p } label: {
                    Text(p.rawValue)
                        .font(.system(size: 15, weight: p == period ? .semibold : .regular))
                        .foregroundColor(p == period ? .white : palette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(p == period ? palette.brand : Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(palette.backgroundSecondary, in: Capsule())
    }

    // MARK: - 总

    private var streakBanner: some View {
        let days = max(1, store.readingDays)
        return Text("第 \(days) 天，慢慢熟悉中 🤝")
            .font(.system(size: 19, weight: .semibold))
            .foregroundColor(palette.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 14)
            .padding(.horizontal, 14)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 16))
    }

    private var totalContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            streakBanner
            cardGrid(seconds: store.stats.totalSeconds, docs: store.bookCount,
                     pages: store.stats.totalPages, words: totalWords)
            chart14Card
            heat30Card
            topFilesCard
            shareCard
        }
    }

    private func cardGrid(seconds: Double, docs: Int, pages: Int, words: Int) -> some View {
        let t = timeText(seconds)
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            statCard("总阅读时长", t.0, t.1, "clock.fill", .orange)
            statCard("阅读文档数", "\(docs)", "文件", "doc.text.fill", .green)
            statCard("翻页次数", "\(pages)", "页", "book.pages.fill", .purple)
            let wv = words >= 10000 ? (String(format: "%.1f", Double(words) / 10000), "万字") : ("\(words)", "字")
            statCard("阅读字数", wv.0, wv.1, "a.square.fill", .blue)
        }
    }

    private func statCard(_ title: String, _ value: String, _ unit: String, _ icon: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 6) {
                if icon == "a.square.fill" {
                    Text("A").font(.system(size: 12, weight: .heavy)).foregroundColor(.white)
                        .frame(width: 20, height: 20)
                        .background(color, in: RoundedRectangle(cornerRadius: 4))
                } else {
                    Image(systemName: icon).font(.system(size: 15, weight: .semibold)).foregroundColor(color)
                }
                Text(title).font(.system(size: 15, weight: .semibold)).foregroundColor(color)
            }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(.system(size: 30, weight: .bold)).foregroundColor(palette.textPrimary)
                Text(unit).font(.system(size: 14)).foregroundColor(palette.textPrimary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 10))
    }

    private func timeText(_ seconds: Double) -> (String, String) {
        if seconds >= 3600 { return (String(format: "%.1f", seconds / 3600), "小时") }
        if seconds >= 60 { return ("\(Int(seconds / 60))", "分钟") }
        return ("\(Int(seconds))", "秒")
    }

    private func dayKey(daysAgo: Int) -> String {
        let d = calendar.date(byAdding: .day, value: -daysAgo, to: Date()) ?? Date()
        return ReadingStatsStore.dayKey(d)
    }

    private var last14: [(key: String, stat: DailyReadingStat)] {
        (0..<14).reversed().map { i in
            let k = dayKey(daysAgo: i)
            return (k, store.stats.daily[k] ?? DailyReadingStat())
        }
    }

    private var last30: [(key: String, stat: DailyReadingStat)] {
        (0..<30).reversed().map { i in
            let k = dayKey(daysAgo: i)
            return (k, store.stats.daily[k] ?? DailyReadingStat())
        }
    }

    private func weekdayShort(_ key: String) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        guard let d = f.date(from: key) else { return "" }
        let w = calendar.component(.weekday, from: d)
        return ["日", "一", "二", "三", "四", "五", "六"][w - 1]
    }

    private var last7: [(key: String, stat: DailyReadingStat)] { Array(last14.suffix(7)) }

    private var chart14Card: some View {
        let data = last7
        let maxSec = max(data.map { $0.stat.seconds }.max() ?? 0, 1)
        return VStack(alignment: .leading, spacing: 8) {
            Text("最近7天").font(.system(size: 22, weight: .bold)).foregroundColor(palette.textPrimary)
            Text("每日阅读时间").font(.system(size: 14)).foregroundColor(palette.textSecondary)
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(Array(data.enumerated()), id: \.offset) { _, item in
                    VStack(spacing: 4) {
                        Spacer(minLength: 0)
                        if item.stat.seconds > 0 {
                            Text(minutesLabel(item.stat.seconds))
                                .font(.system(size: 10)).foregroundColor(palette.textTertiary)
                        }
                        RoundedRectangle(cornerRadius: 6)
                            .fill(LinearGradient(colors: [Color(red: 0.86, green: 0.93, blue: 0.45),
                                                          Color(red: 0.66, green: 0.82, blue: 0.22)],
                                                 startPoint: .top, endPoint: .bottom))
                            .frame(height: max(2, 140 * item.stat.seconds / maxSec))
                        Text("周" + weekdayShort(item.key))
                            .font(.system(size: 10))
                            .foregroundColor(palette.textTertiary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 190)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 16))
    }

    private func minutesLabel(_ s: Double) -> String {
        let m = s / 60
        if m >= 60 { return String(format: "%.1fh", m / 60) }
        return String(format: "%.1fm", m)
    }

    private var heat30Card: some View {
        let maxSec = max(last30.map { $0.stat.seconds }.max() ?? 0, 1)
        return VStack(alignment: .leading, spacing: 8) {
            Text("最近30天").font(.system(size: 22, weight: .bold)).foregroundColor(palette.textPrimary)
            Text("每日阅读时间").font(.system(size: 14)).foregroundColor(palette.textSecondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 15), spacing: 4) {
                ForEach(Array(last30.enumerated()), id: \.offset) { _, item in
                    RoundedRectangle(cornerRadius: 7)
                        .fill(item.stat.seconds > 0 ? palette.brand.opacity(min(1, 0.3 + 0.7 * item.stat.seconds / maxSec)) : palette.backgroundSecondary)
                        .aspectRatio(1, contentMode: .fit)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 10))
    }

    private var topFiles: [(title: String, seconds: Double)] {
        var sums: [UUID: Double] = [:]
        for s in store.sessions { sums[s.bookId, default: 0] += s.seconds }
        return sums.compactMap { id, sec in
            guard let b = library.books.first(where: { $0.id == id }) else { return nil }
            return (b.title, sec)
        }.sorted { $0.seconds > $1.seconds }.prefix(10).map { $0 }
    }

    private var topFilesCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("阅读时间最长的文件").font(.system(size: 20, weight: .bold)).foregroundColor(palette.textPrimary)
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12)).foregroundColor(palette.textTertiary)
            }
            Text("阅读时间最长的前10个文件").font(.system(size: 13)).foregroundColor(palette.textSecondary)
            if topFiles.isEmpty {
                Text("暂无数据").font(.system(size: 13)).foregroundColor(palette.textTertiary).padding(.vertical, 10)
            } else {
                ForEach(Array(topFiles.prefix(10).enumerated()), id: \.offset) { _, f in
                    HStack {
                        Text(f.title).font(.system(size: 14)).lineLimit(1).foregroundColor(palette.textPrimary)
                        Spacer()
                        Text(timeText(f.seconds).0 + timeText(f.seconds).1)
                            .font(.system(size: 12)).foregroundColor(palette.textSecondary)
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 10))
    }

    private var shareText: String {
        let mins = Int(store.stats.totalSeconds / 60)
        return "我在 TXT阅读器 已阅读 \(mins) 分钟 · \(store.stats.totalPages) 页 · \(totalWords) 字 · \(store.bookCount) 本书"
    }

    private var shareCard: some View {
        ShareLink(item: shareText) {
            VStack(alignment: .leading, spacing: 4) {
                Text("分享统计").font(.system(size: 16, weight: .semibold)).foregroundColor(palette.textPrimary)
                Text("分享你的阅读成就").font(.system(size: 12)).foregroundColor(palette.textSecondary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 10))
        }
    }

    // MARK: - 日/周/月/年

    private var selectedDay: Date {
        calendar.date(byAdding: .day, value: dayOffset, to: Date()) ?? Date()
    }

    private var rangeSeconds: Double { rangeStats.seconds }
    private var rangeStats: (seconds: Double, pages: Int) {
        switch period {
        case .day:
            let d = store.stats.daily[ReadingStatsStore.dayKey(selectedDay)] ?? DailyReadingStat()
            return (d.seconds, d.pages)
        case .week:
            let list = calendarWeekKeys.compactMap { store.stats.daily[$0] }
            return (list.reduce(0) { $0 + $1.seconds }, list.reduce(0) { $0 + $1.pages })
        case .month:
            let keys = store.stats.daily.filter { $0.key.hasPrefix(monthKey) }
            return (keys.reduce(0) { $0 + $1.value.seconds }, keys.reduce(0) { $0 + $1.value.pages })
        case .year:
            let keys = store.stats.daily.filter { $0.key.hasPrefix(yearKey) }
            return (keys.reduce(0) { $0 + $1.value.seconds }, keys.reduce(0) { $0 + $1.value.pages })
        case .total:
            return (store.stats.totalSeconds, store.stats.totalPages)
        }
    }

    private var rangeDocsValue: Int {
        guard let daily = store.stats.dailyBookIDs else { return store.bookCount }
        var ids = Set<String>()
        switch period {
        case .day: ids = Set(daily[ReadingStatsStore.dayKey(selectedDay)] ?? [])
        case .week: for k in calendarWeekKeys { ids.formUnion(daily[k] ?? []) }
        case .month: for (k, v) in daily where k.hasPrefix(monthKey) { ids.formUnion(v) }
        case .year: for (k, v) in daily where k.hasPrefix(yearKey) { ids.formUnion(v) }
        case .total: return store.bookCount
        }
        return ids.count
    }

    private var rangeWordsValue: Int {
        switch period {
        case .day: return store.stats.daily[ReadingStatsStore.dayKey(selectedDay)]?.words ?? 0
        case .week: return calendarWeekKeys.compactMap { store.stats.daily[$0] }.reduce(0) { $0 + ($1.words ?? 0) }
        case .month: return store.stats.daily.filter { $0.key.hasPrefix(monthKey) }.reduce(0) { $0 + ($1.value.words ?? 0) }
        case .year: return store.stats.daily.filter { $0.key.hasPrefix(yearKey) }.reduce(0) { $0 + ($1.value.words ?? 0) }
        case .total: return totalWords
        }
    }

    private var monthKey: String { String(ReadingStatsStore.dayKey(Date()).prefix(7)) }
    private var yearKey: String { String(ReadingStatsStore.dayKey(Date()).prefix(4)) }

    private var rangeTitle: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        switch period {
        case .day: f.dateFormat = "M月d日"; return f.string(from: selectedDay)
        case .week:
            let comps = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: Date())
            let start = calendar.date(from: comps) ?? Date()
            let end = calendar.date(byAdding: .day, value: 6, to: start) ?? Date()
            f.dateFormat = "M月d日"
            return f.string(from: start) + " – " + f.string(from: end)
        case .month: f.dateFormat = "yyyy年M月"; return f.string(from: Date())
        case .year: f.dateFormat = "yyyy年"; return f.string(from: Date())
        case .total: return ""
        }
    }

    private var rangeContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                if period == .day {
                    Button { dayOffset -= 1 } label: { Image(systemName: "chevron.left").foregroundColor(palette.textPrimary) }
                    Spacer()
                    Text(rangeTitle).font(.system(size: 17, weight: .semibold)).foregroundColor(palette.textPrimary)
                    Spacer()
                    Button { dayOffset += 1 } label: { Image(systemName: "chevron.right").foregroundColor(palette.textPrimary) }
                } else {
                    Spacer()
                    Text(rangeTitle).font(.system(size: 17, weight: .semibold)).foregroundColor(palette.textPrimary)
                    Spacer()
                }
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 14)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 10))

            if rangeSeconds <= 0 {
                VStack(spacing: 10) {
                    Image(systemName: "book").font(.system(size: 44)).foregroundColor(palette.textTertiary)
                    Text("暂无阅读记录").font(.system(size: 20, weight: .bold)).foregroundColor(palette.textPrimary)
                    Text(period == .day ? "今天" : rangeTitle).font(.system(size: 15)).foregroundColor(palette.textSecondary)
                    Text("在这个时间段还没有阅读记录").font(.system(size: 13)).foregroundColor(palette.textSecondary)
                    Text("开始阅读来记录你的进度吧").font(.system(size: 13)).foregroundColor(palette.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 90)
            } else {
                cardGrid(seconds: rangeSeconds, docs: rangeDocsValue, pages: rangeStats.pages, words: rangeWordsValue)
            }
        }
    }
}