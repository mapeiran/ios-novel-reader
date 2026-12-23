import SwiftUI

/// 「我的」：阅读统计 + 最近阅读
struct ProfileView: View {
    @EnvironmentObject var library: LibraryStore
    @Environment(\.appPalette) private var palette
    @StateObject private var stats = ReadingStatsStore.shared

    var body: some View {
        NavigationStack {
            List {
                Section("阅读统计") {
                    HStack(spacing: 12) {
                        statCard(title: "总时长", value: formatDuration(stats.stats.totalSeconds))
                        statCard(title: "阅读天数", value: "\(stats.readingDays) 天")
                    }
                    HStack(spacing: 12) {
                        statCard(title: "翻页数", value: "\(stats.stats.totalPages)")
                        statCard(title: "书籍数", value: "\(library.books.count) 本")
                    }
                    HStack {
                        Text("今日阅读")
                        Spacer()
                        Text(formatDuration(stats.todaySeconds)).foregroundColor(.secondary)
                    }
                }

                Section {
                    NavigationLink("阅读统计详情") { ReadingStatsDetailView() }
                    NavigationLink("年度阅读报告") { ReadingReportView() }
                }

                Section("最近阅读") {
                    let recent = library.books.sorted { ($0.lastReadAt ?? .distantPast) > ($1.lastReadAt ?? .distantPast) }.prefix(5)
                    if recent.isEmpty {
                        Text("暂无阅读记录").foregroundColor(.secondary)
                    } else {
                        ForEach(Array(recent)) { book in
                            HStack(spacing: 10) {
                                BookCoverView(book: book, width: 32, height: 44)
                                VStack(alignment: .leading) {
                                    Text(book.title).font(.subheadline).lineLimit(1)
                                    Text("\(Int(book.progress * 100))%").font(.caption2).foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("我的")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    NavigationLink("统计详情") { ReadingStatsDetailView() }
                }
            }
        }
    }

    private func statCard(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption).foregroundColor(palette.textSecondary)
            Text(value).font(.title3).fontWeight(.semibold).foregroundColor(palette.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(palette.divider.opacity(0.7), lineWidth: 0.5))
    }

    private func formatDuration(_ seconds: Double) -> String {
        let mins = Int(seconds) / 60
        if mins < 60 { return "\(mins) 分钟" }
        return "\(mins / 60) 小时 \(mins % 60) 分"
    }
}
