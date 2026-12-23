import SwiftUI

/// Readingo 风格「存储空间整理」（简化版）
struct StorageCleanView: View {
    @Environment(\.appPalette) private var palette
    @State private var tick = 0

    private var docs: URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0] }
    private var root: URL { docs.appendingPathComponent("TXTReader", isDirectory: true) }

    private func size(_ url: URL?) -> Int64 {
        guard let url else { return 0 }
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else { return 0 }
        if !isDir.boolValue {
            if let rv = try? url.resourceValues(forKeys: [.fileSizeKey]), let s = rv.fileSize { return Int64(s) }
            return 0
        }
        guard let e = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey]) else { return 0 }
        var total: Int64 = 0
        for case let f as URL in e {
            if let rv = try? f.resourceValues(forKeys: [.fileSizeKey]), let s = rv.fileSize { total += Int64(s) }
        }
        return total
    }

    private func text(_ n: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: n, countStyle: .file)
    }

    private var total: Int64 { size(root) }
    private var booksSize: Int64 { size(root.appendingPathComponent("Books", isDirectory: true)) }
    private var chaptersSize: Int64 { size(root.appendingPathComponent("chapters.json")) }
    private var booksFileSize: Int64 { size(root.appendingPathComponent("books.json")) }
    private var statsSize: Int64 { size(root.appendingPathComponent("stats.json")) }
    private var other: Int64 { max(0, total - booksSize - chaptersSize - booksFileSize - statsSize) }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text(text(total)).font(.system(size: 32, weight: .bold)).foregroundColor(palette.textPrimary)
                    Text("应用数据占用空间").font(.caption).foregroundColor(palette.textSecondary)
                }
                .padding(.vertical, 4)
            }
            Section("占用明细") {
                row("书籍正文", booksSize)
                row("章节数据", chaptersSize)
                row("书库数据", booksFileSize)
                row("阅读统计", statsSize)
                row("其它（书签/主题/笔记…）", other)
            }
            Section {
                Button(role: .destructive) {
                    try? FileManager.default.removeItem(at: docs.appendingPathComponent("tmp"))
                    tick += 1
                } label: { Text("清理临时文件") }
            } footer: {
                Text("清理只删除临时目录，不影响书库、章节、书签与阅读进度。").font(.caption)
            }
        }
        .id(tick)
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("存储空间整理")
    }

    private func row(_ title: String, _ n: Int64) -> some View {
        HStack {
            Text(title).foregroundColor(palette.textPrimary)
            Spacer()
            Text(text(n)).foregroundColor(palette.textSecondary)
        }
    }
}