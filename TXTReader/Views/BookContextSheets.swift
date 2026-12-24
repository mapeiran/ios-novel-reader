import SwiftUI
import PhotosUI

/// 长按「阅读统计」：本书的阅读时长 / 翻页 / 天数
struct BookReadingStatsSheet: View {
    let book: Book
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appPalette) private var palette
    @ObservedObject private var statsStore = ReadingStatsStore.shared

    private var sessions: [ReadingSession] { statsStore.sessions.filter { $0.bookId == book.id } }
    private var seconds: Double { sessions.reduce(0) { $0 + $1.seconds } }
    private var pages: Int { sessions.reduce(0) { $0 + $1.pages } }
    private var days: Int {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return Set(sessions.map { f.string(from: $0.startedAt) }).count
    }
    private var timeText: String {
        let t = Int(seconds)
        if t >= 3600 { return "\(t / 3600) 小时 \((t % 3600) / 60) 分" }
        if t >= 60 { return "\(t / 60) 分钟" }
        return "\(t) 秒"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        BookCoverView(book: book, width: 46, height: 62, cornerRadius: 4)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(book.title).font(.system(size: 16, weight: .semibold)).foregroundColor(palette.textPrimary).lineLimit(2)
                            Text("\(Int(book.progress * 100))% · \(book.totalChars) 字").font(.system(size: 12)).foregroundColor(palette.textSecondary)
                        }
                    }
                }
                Section("阅读统计") {
                    statRow("阅读时长", timeText)
                    statRow("翻页次数", "\(pages) 页")
                    statRow("阅读天数", "\(days) 天")
                    statRow("阅读次数", "\(sessions.count) 次")
                    statRow("总字数", "\(book.totalChars) 字")
                    statRow("当前进度", "\(Int(book.progress * 100))%")
                }
                if let d = book.lastReadAt {
                    Section("最近阅读") {
                        Text(d.formatted(date: .abbreviated, time: .shortened)).foregroundColor(palette.textSecondary)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("阅读统计")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
    }

    private func statRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundColor(palette.textPrimary)
            Spacer()
            Text(value).foregroundColor(palette.textSecondary)
        }
    }
}

/// 长按「上传封面」
struct BookCoverPickerSheet: View {
    let book: Book
    @EnvironmentObject var library: LibraryStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appPalette) private var palette
    @State private var item: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                BookCoverView(book: book, width: 150, height: 198, cornerRadius: 10)
                    .shadow(radius: 8)
                PhotosPicker(selection: $item, matching: .images) {
                    Label("从相册选择封面", systemImage: "photo")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(palette.brand, in: RoundedRectangle(cornerRadius: 12))
                }
                if book.coverData != nil {
                    Button("移除封面", role: .destructive) {
                        var b = book
                        b.coverData = nil
                        library.update(b)
                        dismiss()
                    }
                    .font(.system(size: 15))
                }
                Spacer()
            }
            .padding(20)
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("上传封面")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } } }
            .onChange(of: item) { it in
                guard let it else { return }
                Task {
                    if let data = try? await it.loadTransferable(type: Data.self) {
                        var b = book
                        b.coverData = data
                        library.update(b)
                        dismiss()
                    }
                }
            }
        }
    }
}
