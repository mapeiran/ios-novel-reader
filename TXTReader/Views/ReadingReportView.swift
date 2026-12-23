import SwiftUI

/// 年度阅读报告 + 阅读轨迹
struct ReadingReportView: View {
    @Environment(\.appPalette) private var palette
    @EnvironmentObject var library: LibraryStore
    @ObservedObject var store = ReadingStatsStore.shared
    @State private var year = Calendar.current.component(.year, from: Date())

    private var years: [Int] {
        let fromData = Set(store.stats.daily.keys.compactMap { Int($0.prefix(4)) })
        let current = Calendar.current.component(.year, from: Date())
        return Array(fromData.union([current])).sorted(by: >)
    }

    private var yearPrefix: String { "\(year)-" }

    private var yearStats: [DailyReadingStat] {
        store.stats.daily.filter { $0.key.hasPrefix(yearPrefix) }.map(\.value)
    }

    private var totalSeconds: Double { yearStats.reduce(0) { $0 + $1.seconds } }
    private var totalPages: Int { yearStats.reduce(0) { $0 + $1.pages } }
    private var daysRead: Int { yearStats.filter { $0.seconds > 0 }.count }

    private var months: [Double] {
        var m = [Double](repeating: 0, count: 12)
        for (k, v) in store.stats.daily where k.hasPrefix(yearPrefix) {
            if let month = Int(k.dropFirst(5).prefix(2)), (1...12).contains(month) {
                m[month - 1] += v.seconds
            }
        }
        return m
    }

    private var sessions: [ReadingSession] {
        store.sessions
            .filter { Calendar.current.component(.year, from: $0.startedAt) == year }
            .sorted { $0.startedAt > $1.startedAt }
    }

    var body: some View {
        List {
            Section {
                Picker("年份", selection: $year) {
                    ForEach(years, id: \.self) { y in
                        Text("\(String(y)) 年").tag(y)
                    }
                }
            }

            Section("\(String(year)) 年度总览") {
                HStack(spacing: 12) {
                    stat("总时长", formatDuration(totalSeconds))
                    stat("阅读天数", "\(daysRead) 天")
                }
                HStack(spacing: 12) {
                    stat("翻页数", "\(totalPages)")
                    stat("读完的书", "\(library.books.filter { $0.status == .finished }.count) 本")
                }
                statRow("日均时长", daysRead > 0 ? formatDuration(totalSeconds / Double(daysRead)) : "—")
            }

            Section("月度分布") {
                monthlyBars
            }

            Section {
                ShareLink("分享年度阅读报告", item: reportShareText)
            }

            Section("阅读轨迹（\(sessions.count) 条）") {
                if sessions.isEmpty {
                    Text("暂无阅读记录").foregroundColor(.secondary)
                }
                ForEach(sessions.prefix(50)) { s in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(bookTitle(s.bookId)).font(.subheadline).lineLimit(1)
                            Text(dateText(s.startedAt)).font(.caption2).foregroundColor(.secondary)
                        }
                        Spacer()
                        Text(formatDuration(s.seconds)).font(.caption)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("年度阅读报告")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var reportShareText: String {
        let finished = library.books.filter { $0.status == .finished }.count
        return "\(String(year)) 年度阅读报告：阅读 \(formatDuration(totalSeconds))，\(daysRead) 天，翻页 \(totalPages) 次，读完 \(finished) 本。"
    }

    private var monthlyBars: some View {
        let maxVal = max(months.max() ?? 0, 1)
        return HStack(alignment: .bottom, spacing: 3) {
            ForEach(0..<12, id: \.self) { i in
                VStack(spacing: 2) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.accentColor.opacity(0.7))
                        .frame(height: max(2, CGFloat(months[i] / maxVal) * 100))
                    Text("\(i + 1)").font(.system(size: 9)).foregroundColor(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .bottom)
        .padding(.vertical, 4)
    }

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

    private func bookTitle(_ id: UUID) -> String {
        library.books.first { $0.id == id }?.title ?? "未知书籍"
    }

    private func dateText(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm"
        return f.string(from: date)
    }

    private func formatDuration(_ seconds: Double) -> String {
        let mins = Int(seconds) / 60
        if mins < 60 { return "\(mins) 分钟" }
        return "\(mins / 60) 小时 \(mins % 60) 分"
    }
}
