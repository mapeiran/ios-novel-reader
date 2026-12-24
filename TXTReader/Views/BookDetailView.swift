import SwiftUI
import PhotosUI

/// 书籍详情：作者编辑、阅读状态、标签、文件信息
struct BookDetailView: View {
    @EnvironmentObject var library: LibraryStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appPalette) private var palette
    @State private var book: Book
    @State private var newTag = ""
    @State private var coverItem: PhotosPickerItem?
    @State private var conversionMessage: String?
    @State private var showClearConfirm = false
    @ObservedObject private var statsStore = ReadingStatsStore.shared
    @ObservedObject private var categoryStore = CategoryStore.shared
    @State private var coverCandidates: [CoverCandidate] = []
    @State private var showCoverMatch = false
    @State private var newRoleName = ""
    @State private var newRoleColor: Color = .yellow
    let onRead: (Book) -> Void

    init(book: Book, onRead: @escaping (Book) -> Void = { _ in }) {
        _book = State(initialValue: book)
        self.onRead = onRead
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(alignment: .top, spacing: 16) {
                        BookCoverView(book: book, width: 80, height: 106)
                        VStack(alignment: .leading, spacing: 8) {
                            Text(book.title).font(.headline)
                            TextField("作者", text: Binding(
                                get: { book.author ?? "" },
                                set: { book.author = $0.isEmpty ? nil : $0; library.update(book) }))
                                .textFieldStyle(.roundedBorder)
                            Text("\(Int(book.progress * 100))% · \(book.chapterCount) 章")
                                .font(.caption).foregroundColor(.secondary)
                        }
                    }
                }

                Section("阅读状态") {
                    Picker("状态", selection: Binding(
                        get: { book.status },
                        set: { book.status = $0; library.update(book) })) {
                        ForEach(ReadingStatus.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }

                Section("分类") {
                    Picker("书架分类", selection: Binding(
                        get: { book.categoryID?.uuidString ?? "" },
                        set: { v in book.categoryID = UUID(uuidString: v); library.update(book) })) {
                        Text("未分类").tag("")
                        ForEach(categoryStore.categories) { c in
                            Text(categoryStore.path(of: c)).tag(c.id.uuidString)
                        }
                    }
                    Toggle("书架置顶", isOn: Binding(
                        get: { book.pinned == true },
                        set: { book.pinned = $0 ? true : nil; library.update(book) }))
                }

                Section("封面") {
                    HStack(spacing: 12) {
                        BookCoverView(book: book, width: 50, height: 66)
                        PhotosPicker(selection: $coverItem, matching: .images) { Text("选择自定义封面") }
                        Button("在线匹配封面") { matchCoverOnline() }
                        if book.coverData != nil {
                            Button("移除封面", role: .destructive) {
                                book.coverData = nil
                                library.update(book)
                            }
                        }
                    }
                }
                .onChange(of: coverItem) { item in
                    guard let item else { return }
                    Task {
                        if let data = try? await item.loadTransferable(type: Data.self) {
                            book.coverData = data
                            library.update(book)
                        }
                    }
                }

                Section("书评") {
                    TextEditor(text: Binding(
                        get: { book.review ?? "" },
                        set: { book.review = $0; library.update(book) }))
                        .frame(minHeight: 70)
                }

                Section("简介") {
                    TextEditor(text: Binding(
                        get: { book.summary ?? "" },
                        set: { book.summary = $0; library.update(book) }))
                        .frame(minHeight: 70)
                }

                Section("评分") {
                    HStack(spacing: 8) {
                        ForEach(1...5, id: \.self) { i in
                            Button {
                                var nb = book
                                nb.rating = (book.rating == i) ? nil : i
                                book = nb
                                library.update(nb)
                            } label: {
                                Image(systemName: i <= (book.rating ?? 0) ? "star.fill" : "star")
                                    .font(.system(size: 22))
                                    .foregroundColor(i <= (book.rating ?? 0) ? .yellow : palette.textTertiary)
                            }
                            .buttonStyle(.plain)
                        }
                        Spacer()
                        if book.rating != nil {
                            Button("清除") {
                                var nb = book; nb.rating = nil; book = nb; library.update(nb)
                            }
                            .font(.system(size: 12)).foregroundColor(palette.textSecondary)
                        }
                    }
                }

                Section("标签") {
                    if book.tags.isEmpty {
                        Text("暂无标签").foregroundColor(.secondary)
                    }
                    ForEach(book.tags, id: \.self) { tag in
                        HStack {
                            Text(tag)
                            Spacer()
                            Button(role: .destructive) { removeTag(tag) } label: {
                                Image(systemName: "minus.circle")
                            }
                        }
                    }
                    HStack {
                        TextField("新标签", text: $newTag)
                        Button("添加") { addTag() }
                            .disabled(newTag.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }

                Section("本书阅读") {
                    row("阅读时长", durationText(bookSeconds))
                    row("阅读天数", "\(bookDays) 天")
                    row("翻页", "\(bookPages) 次")
                }

                Section("角色高亮") {
                    ForEach(book.roles ?? []) { role in
                        HStack {
                            Circle().fill(Color(UIColor(hexString: role.colorHex) ?? .systemYellow))
                                .frame(width: 14, height: 14)
                            Text(role.name)
                            Spacer()
                            Button(role: .destructive) { removeRole(role) } label: {
                                Image(systemName: "minus.circle")
                            }
                        }
                    }
                    HStack {
                        TextField("角色名", text: $newRoleName)
                        ColorPicker("", selection: $newRoleColor, supportsOpacity: false)
                        Button("添加") { addRole() }
                            .disabled(newRoleName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    Text("阅读时角色名会按这里的颜色染色")
                        .font(.caption).foregroundColor(.secondary)
                }

                Section("文件信息") {
                    row("字数", "\(book.totalChars) 字")
                    row("文件大小", byteText(book.fileSize))
                    row("编码", book.encoding)
                    row("添加时间", dateText(book.addedAt))
                    if let last = book.lastReadAt { row("最近阅读", dateText(last)) }
                }

                Section("分享") {
                    ShareLink("分享书籍信息", item: shareText)
                    ShareLink("分享书籍文件", item: URL(fileURLWithPath: book.filePath))
                }

                Section("转换") {
                    Button("转换为 EPUB（新建书籍）") { convertToEpub() }
                    NavigationLink("手动分章") { ManualChapterView(book: book) }
                }

                Section {
                    Button("继续阅读") { onRead(book) }
                    Button("清空本书阅读数据", role: .destructive) { showClearConfirm = true }
                    Button("删除本书", role: .destructive) { library.delete(book); dismiss() }
                }
                .confirmationDialog("清空本书阅读数据？", isPresented: $showClearConfirm, titleVisibility: .visible) {
                    Button("清空", role: .destructive) {
                        library.clearReadingData(for: book)
                        book.progress = 0
                        book.lastReadAt = nil
                        book.status = .reading
                    }
                    Button("取消", role: .cancel) {}
                } message: {
                    Text("会移除本书的书签、笔记、划线、阅读进度（书仍留在书架）")
                }
            }
            .scrollContentBackground(.hidden)
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("书籍详情")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showCoverMatch) {
                CoverMatchView(candidates: coverCandidates) { url in
                    downloadCover(url)
                }
            }
            .alert("提示", isPresented: Binding(get: { conversionMessage != nil },
                                               set: { if !$0 { conversionMessage = nil } })) {
                Button("好", role: .cancel) { conversionMessage = nil }
            } message: { Text(conversionMessage ?? "") }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } }
            }
        }
    }

    private var bookSessions: [ReadingSession] {
        statsStore.sessions.filter { $0.bookId == book.id }
    }

    private var bookSeconds: Double { bookSessions.reduce(0) { $0 + $1.seconds } }
    private var bookPages: Int { bookSessions.reduce(0) { $0 + $1.pages } }
    private var bookDays: Int {
        Set(bookSessions.map { ReadingStatsStore.dayKey($0.startedAt) }).count
    }

    private func durationText(_ seconds: Double) -> String {
        let mins = Int(seconds) / 60
        if mins < 60 { return "\(mins) 分钟" }
        return "\(mins / 60) 小时 \(mins % 60) 分"
    }

    private var shareText: String {
        var s = "《\(book.title)》"
        if let a = book.author, !a.isEmpty { s += " 作者：\(a)" }
        s += "\n\(book.chapterCount) 章 · \(book.totalChars) 字 · 阅读进度 \(Int(book.progress * 100))%"
        if let r = book.review, !r.isEmpty { s += "\n我的书评：\(r)" }
        return s
    }

    private func addRole() {
        let n = newRoleName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty else { return }
        var r = book.roles ?? []
        r.append(BookRole(name: n, colorHex: UIColor(newRoleColor).hexRGB))
        book.roles = r
        library.update(book)
        newRoleName = ""
    }

    private func removeRole(_ role: BookRole) {
        book.roles?.removeAll { $0.id == role.id }
        library.update(book)
    }

    private func matchCoverOnline() {
        let q = book.title.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        guard let url = URL(string: "https://www.googleapis.com/books/v1/volumes?q=intitle:\(q)&maxResults=8") else { return }
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any]
                let items = obj?["items"] as? [[String: Any]] ?? []
                var out: [CoverCandidate] = []
                for it in items {
                    guard let vi = it["volumeInfo"] as? [String: Any],
                          let links = vi["imageLinks"] as? [String: Any],
                          let thumb = links["thumbnail"] as? String else { continue }
                    let u = thumb.replacingOccurrences(of: "http://", with: "https://")
                    out.append(CoverCandidate(title: vi["title"] as? String ?? book.title, url: u))
                }
                await MainActor.run {
                    if out.isEmpty { conversionMessage = "没找到候选封面" }
                    else { coverCandidates = out; showCoverMatch = true }
                }
            } catch {
                await MainActor.run { conversionMessage = "在线匹配失败：\(error.localizedDescription)" }
            }
        }
    }

    private func downloadCover(_ urlString: String) {
        guard let url = URL(string: urlString) else { return }
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                if UIImage(data: data) != nil {
                    await MainActor.run {
                        book.coverData = data
                        library.update(book)
                        conversionMessage = "封面已更新"
                    }
                }
            } catch {
                await MainActor.run { conversionMessage = "下载封面失败：\(error.localizedDescription)" }
            }
        }
    }

    private func convertToEpub() {
        let chapters = library.chapters(for: book)
        let text = BookTextService.fullText(of: book)
        let data = EpubExporter.makeEpub(book: book, chapters: chapters, text: text)
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(book.title + ".epub")
        do {
            try data.write(to: tmp)
            Task {
                do {
                    let (nb, chs) = try await BookImportService(storage: library.storage).importFile(from: tmp)
                    await MainActor.run { library.add(nb, chapters: chs) }
                    conversionMessage = "已转换为 EPUB，新书《\(nb.title)》已加入书架"
                } catch {
                    conversionMessage = "转换失败：\(error.localizedDescription)"
                }
            }
        } catch {
            conversionMessage = "转换失败：\(error.localizedDescription)"
        }
    }

    private func row(_ k: String, _ v: String) -> some View {
        HStack { Text(k); Spacer(); Text(v).foregroundColor(.secondary) }
    }

    private func addTag() {
        let t = newTag.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !book.tags.contains(t) else { return }
        book.tags.append(t)
        library.update(book)
        newTag = ""
    }

    private func removeTag(_ tag: String) {
        book.tags.removeAll { $0 == tag }
        library.update(book)
    }

    private func byteText(_ size: Int64) -> String {
        let f = ByteCountFormatter()
        f.countStyle = .file
        return f.string(fromByteCount: size)
    }

    private func dateText(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.string(from: date)
    }
}