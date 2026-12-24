import SwiftUI
import UniformTypeIdentifiers

enum ShelfSort: String, CaseIterable, Identifiable {
    case added = "添加时间"
    case lastRead = "阅读时间"
    case title = "书名"
    case progress = "阅读进度"
    var id: String { rawValue }
}

enum ShelfLayoutMode: String, CaseIterable, Identifiable {
    case grid = "网格"
    case list = "列表"
    case waterfall = "瀑布流"
    case large = "大列表"
    case detail = "详情列表"
    case minimal = "极简"
    case spine = "书脊"
    var id: String { rawValue }
}

enum ShelfCategoryFilter: Hashable {
    case all
    case uncategorized
    case category(UUID)
}

struct BookshelfView: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var settings: ReaderSettings
    @Environment(\.appPalette) private var palette

    @State private var searchText = ""
    @State private var sort: ShelfSort = .added
    @State private var readingBook: Book?
    @State private var openingBook: Book?
    @State private var showImporter = false
    @State private var importing = false
    @Namespace private var coverNS
    @State private var message: String?
    @AppStorage("shelfLayout") private var layout: ShelfLayoutMode = .grid
    @AppStorage("shelfShowCategories") private var showCategoryChips = false
    @State private var filterProgress = "全部"
    @State private var authorFilter: String?
    @State private var quickFilter = ""
    @State private var filterConditionMode = "全部满足"
    @State private var showFilterPanel = false
    @State private var showShelfAdvanced = false
    @State private var contextStatsBook: Book?
    @State private var contextRenameBook: Book?
    @State private var contextRenameText = ""
    @State private var contextMoveBook: Book?
    @State private var contextCoverBook: Book?
    @State private var filterSize = "全部"
    @State private var filterFormat = "全部"
    @State private var filterWordCount = "全部"
    @State private var filterRating = "全部"

    private var hasExtraFilters: Bool {
        filterProgress != "全部" || filterSize != "全部" || filterFormat != "全部" || filterWordCount != "全部" || filterRating != "全部"
    }
    @State private var detailBook: Book?
    @State private var tagFilter: String?
    @State private var categoryFilter: ShelfCategoryFilter = .all
    @State private var showCategoryManager = false
    @State private var selectionMode = false
    @State private var selectedIDs: Set<UUID> = []
    @State private var showBatchDeleteConfirm = false
    @State private var showBatchTagAlert = false
    @State private var batchTag = ""
    @State private var showBatchRename = false
    @State private var batchFind = ""
    @State private var batchReplace = ""
    @State private var showScriptDialog = false
    @State private var didAutoOpen = false
    @State private var importedIDs: [UUID] = []
    @State private var showImportCategoryPrompt = false
    @State private var showZipPasswordPrompt = false
    @State private var zipPassword = ""
    @State private var pendingZipURL: URL?
    @ObservedObject private var header = ShelfHeaderStore.shared
    @ObservedObject private var statsStore = ReadingStatsStore.shared
    @ObservedObject private var categoryStore = CategoryStore.shared

    private var importTypes: [UTType] {
        var types: [UTType] = [.plainText, .text, .epub, .html, .zip]
        for ext in ["docx", "md", "markdown", "rtf", "fb2", "htm", "xhtml"] {
            if let t = UTType(filenameExtension: ext), !types.contains(t) { types.append(t) }
        }
        return types
    }

    private var displayedBooks: [Book] {
        var list = library.books
        let kw = searchText.trimmingCharacters(in: .whitespaces)
        if !kw.isEmpty {
            list = list.filter { $0.title.localizedCaseInsensitiveContains(kw) || ($0.author ?? "").localizedCaseInsensitiveContains(kw) }
        }
        if let tag = tagFilter, !tag.isEmpty {
            list = list.filter { $0.tags.contains(tag) }
        }
        if let a = authorFilter, !a.isEmpty {
            list = list.filter { ($0.author ?? "").trimmingCharacters(in: .whitespaces) == a }
        }
        switch quickFilter {
        case "喜欢": list = list.filter { $0.isFavorite }
        case "弃文": list = list.filter { $0.status == .abandoned }
        default: break
        }
        switch categoryFilter {
        case .all:
            break
        case .uncategorized:
            list = list.filter { $0.categoryID == nil }
        case .category(let id):
            var ids = Set(categoryStore.descendants(of: id))
            ids.insert(id)
            list = list.filter { b in
                if let cid = b.categoryID { return ids.contains(cid) }
                return false
            }
        }
        if hasExtraFilters {
            list = list.filter { b in
                var ops: [Bool] = []
                if filterProgress != "全部" {
                    ops.append(filterProgress == "未读" ? b.progress <= 0.001
                               : (filterProgress == "阅读中" ? (b.progress > 0.001 && b.progress < 0.995)
                                  : (filterProgress == "已读" ? b.progress >= 0.995 : true)))
                }
                if filterSize != "全部" {
                    ops.append(filterSize == "小于1MB" ? b.fileSize < 1_000_000
                               : (filterSize == "1-5MB" ? (b.fileSize >= 1_000_000 && b.fileSize <= 5_000_000)
                                  : (filterSize == "大于5MB" ? b.fileSize > 5_000_000 : true)))
                }
                if filterFormat != "全部" {
                    let e = (b.filePath as NSString).pathExtension.uppercased()
                    ops.append((e.isEmpty ? "TXT" : e) == filterFormat)
                }
                if filterWordCount != "全部" {
                    ops.append(filterWordCount == "小于10万" ? b.totalChars < 100_000
                               : (filterWordCount == "10-50万" ? (b.totalChars >= 100_000 && b.totalChars <= 500_000)
                                  : (filterWordCount == "大于50万" ? b.totalChars > 500_000 : true)))
                }
                if filterRating != "全部" {
                    let need: Int = filterRating == "5星" ? 5
                        : (filterRating == "4星及以上" ? 4 : (filterRating == "3星及以上" ? 3 : (filterRating == "2星及以上" ? 2 : 1)))
                    ops.append((b.rating ?? 0) >= need)
                }
                if ops.isEmpty { return true }
                return filterConditionMode == "任一条件" ? ops.contains(true) : ops.allSatisfy { $0 }
            }
        }
        switch sort {
        case .added: list.sort { $0.addedAt > $1.addedAt }
        case .lastRead: list.sort { ($0.lastReadAt ?? .distantPast) > ($1.lastReadAt ?? .distantPast) }
        case .title: list.sort { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        case .progress: list.sort { $0.progress > $1.progress }
        }
        let pinned = list.filter { $0.pinned == true }
        let rest = list.filter { $0.pinned != true }
        return pinned + rest
    }

    private var categoryChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("全部分类", selected: categoryFilter == .all) { categoryFilter = .all }
                ForEach(categoryStore.categories) { c in
                    chip(categoryStore.path(of: c), selected: categoryFilter == .category(c.id)) {
                        categoryFilter = (categoryFilter == .category(c.id)) ? .all : .category(c.id)
                    }
                }
                chip("未分类", selected: categoryFilter == .uncategorized) {
                    categoryFilter = (categoryFilter == .uncategorized) ? .all : .uncategorized
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
    }

    private func migrateLegacyFolders() {
        for b in library.books where b.categoryID == nil {
            guard let f = b.folder?.trimmingCharacters(in: .whitespacesAndNewlines), !f.isEmpty else { continue }
            let c = CategoryStore.shared.ensureTop(name: f)
            var nb = b
            nb.categoryID = c.id
            library.update(nb)
        }
    }

    private func togglePin(_ book: Book) {
        var b = book
        b.pinned = (b.pinned == true) ? nil : true
        library.update(b)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if selectionMode { selectionHeader }
                if let data = header.imageData, let ui = UIImage(data: data) {
                    Image(uiImage: ui)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 130)
                        .frame(maxWidth: .infinity)
                        .clipped()
                }
                shelfHeaderBar
                if showCategoryChips || settings.shelfTopShowCategories { categoryChips }
                shelfTitle
                shelfSearchField
                Group {
                    if library.books.isEmpty {
                        emptyState
                    } else {
                        switch layout {
                        case .grid: grid
                        case .list: list
                        case .waterfall: waterfall
                        case .large: largeList
                        case .detail: detailList
                        case .minimal: minimalList
                        case .spine: spineList
                        }
                    }
                }
            }
            .background(palette.background.ignoresSafeArea())
            .animation(settings.shelfAnimation ? .easeInOut(duration: 0.25) : nil, value: layout)
            .toolbar(.hidden, for: .navigationBar)
            .fileImporter(isPresented: $showImporter, allowedContentTypes: importTypes, allowsMultipleSelection: true) { result in
                handleImport(result)
            }
            .overlay {
                if importing { ProgressView("导入中…").padding(20).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12)) }
            }
            .overlay {
                if let ob = openingBook {
                    ZStack {
                        Color.black.opacity(0.35).ignoresSafeArea()
                        BookCoverView(book: ob, width: 210, height: 277, cornerRadius: settings.shelfCoverCorner ? 10 : 0)
                            .shadow(radius: 16)
                            .matchedGeometryEffect(id: "cover-\(ob.id)", in: coverNS)
                    }
                    .transition(.opacity)
                }
            }
            .alert("提示", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("好", role: .cancel) { message = nil }
            } message: { Text(message ?? "") }
            .fullScreenCover(item: $readingBook) { book in
                if book.isComic == true {
                    ComicReaderView(book: book)
                } else {
                    ReaderContainerView(book: book)
                        .environmentObject(library)
                        .environmentObject(settings)
                }
            }
            .sheet(item: $detailBook) { book in
                BookDetailView(book: book) { read in
                    detailBook = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { readingBook = read }
                }
                .environmentObject(library)
            }
            .sheet(isPresented: $showFilterPanel) {
                ShelfFilterPanel(categoryFilter: $categoryFilter,
                                 tagFilter: $tagFilter,
                                 authorFilter: $authorFilter,
                                 filterProgress: $filterProgress,
                                 filterSize: $filterSize,
                                 filterFormat: $filterFormat,
                                 filterWordCount: $filterWordCount,
                                 filterConditionMode: $filterConditionMode,
                                 filterRating: $filterRating,
                                 quickFilter: $quickFilter)
            }
            .sheet(isPresented: $showShelfAdvanced) { NavigationStack { ShelfSettingsView() } }
            .onAppear {
                let a = ProcessInfo.processInfo.arguments
                if let i = a.firstIndex(of: "-shelfLayout"), i + 1 < a.count, let m = ShelfLayoutMode(rawValue: a[i + 1]) { layout = m }
                migrateLegacyFolders(); autoOpenLastReadIfNeeded()
            }
            .onReceive(NotificationCenter.default.publisher(for: .readingoShelfSelect)) { _ in
                selectionMode.toggle()
                if !selectionMode { selectedIDs.removeAll() }
            }
            .onReceive(NotificationCenter.default.publisher(for: .readingoOpenCategoryManager)) { _ in showCategoryManager = true }
            .onReceive(NotificationCenter.default.publisher(for: .readingoSetShelfLayout)) { note in
                if let raw = note.object as? String, let m = ShelfLayoutMode(rawValue: raw) { layout = m }
            }
            .onReceive(NotificationCenter.default.publisher(for: .readingoSetShelfSort)) { note in
                if let raw = note.object as? String, let s = ShelfSort(rawValue: raw) { sort = s }
            }
            .onReceive(NotificationCenter.default.publisher(for: .readingoImportBooks)) { _ in showImporter = true }
            .onReceive(NotificationCenter.default.publisher(for: .readingoOpenFirstBook)) { _ in
                if let b = displayedBooks.first { readingBook = b }
            }
            .onReceive(NotificationCenter.default.publisher(for: .readingoRandomBook)) { _ in
                if let b = displayedBooks.randomElement() { readingBook = b }
            }
            .sheet(isPresented: $showCategoryManager) { CategoryManagementView().environmentObject(library) }
            .safeAreaInset(edge: .bottom) {
                if selectionMode { selectionBar }
            }
            .confirmationDialog("删除选中的 \(selectedIDs.count) 本书？", isPresented: $showBatchDeleteConfirm, titleVisibility: .visible) {
                Button("删除", role: .destructive) { batchDelete() }
                Button("取消", role: .cancel) {}
            }
            .confirmationDialog("为导入的书选择分类", isPresented: $showImportCategoryPrompt, titleVisibility: .visible) {
                Button("不分类") { assignImportCategory(nil) }
                ForEach(categoryStore.categories) { c in
                    Button(categoryStore.path(of: c)) { assignImportCategory(c.id) }
                }
                Button("取消", role: .cancel) {}
            }
            .alert("压缩包有密码", isPresented: $showZipPasswordPrompt) {
                SecureField("密码", text: $zipPassword)
                Button("确定") { retryZipWithPassword() }
                Button("取消", role: .cancel) {}
            }
            .alert("批量添加标签", isPresented: $showBatchTagAlert) {
                TextField("标签", text: $batchTag)
                Button("添加") { batchAddTag() }
                Button("取消", role: .cancel) {}
            }
            .alert("批量重命名", isPresented: $showBatchRename) {
                TextField("查找（留空 = 加前缀）", text: $batchFind)
                TextField("替换为 / 前缀", text: $batchReplace)
                Button("应用") { batchRename() }
                Button("取消", role: .cancel) {}
            } message: {
                Text("对选中的 \(selectedIDs.count) 本书书名做查找替换")
            }
            .confirmationDialog("繁简互换", isPresented: $showScriptDialog, titleVisibility: .visible) {
                Button("简体 → 繁体") { batchConvertScript(toTraditional: true) }
                Button("繁体 → 简体") { batchConvertScript(toTraditional: false) }
                Button("取消", role: .cancel) {}
            } message: {
                Text("将转换选中的 \(selectedIDs.count) 本书全文，并重新分章")
            }
            .alert("重命名", isPresented: Binding(get: { contextRenameBook != nil }, set: { if !$0 { contextRenameBook = nil } })) {
                TextField("书名", text: $contextRenameText)
                Button("确定") {
                    if let b = contextRenameBook {
                        let t = contextRenameText.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !t.isEmpty { library.rename(b, to: t) }
                    }
                    contextRenameBook = nil
                }
                Button("取消", role: .cancel) { contextRenameBook = nil }
            }
            .confirmationDialog("移动", isPresented: Binding(get: { contextMoveBook != nil }, set: { if !$0 { contextMoveBook = nil } }), titleVisibility: .visible) {
                ForEach(categoryStore.categories) { c in
                    Button(categoryStore.path(of: c)) {
                        if let b = contextMoveBook { var nb = b; nb.categoryID = c.id; library.update(nb) }
                        contextMoveBook = nil
                    }
                }
                Button("未分类") {
                    if let b = contextMoveBook { var nb = b; nb.categoryID = nil; library.update(nb) }
                    contextMoveBook = nil
                }
                Button("取消", role: .cancel) { contextMoveBook = nil }
            }
            .sheet(item: $contextStatsBook) { b in BookReadingStatsSheet(book: b) }
            .sheet(item: $contextCoverBook) { b in BookCoverPickerSheet(book: b) }
        }
    }

    private func retryZipWithPassword() {
        guard let url = pendingZipURL else { return }
        let pw = zipPassword
        importing = true
        Task {
            let service = BookImportService(storage: library.storage)
            do {
                let list = try await service.importZip(from: url, password: pw)
                for (book, chapters) in list {
                    await MainActor.run { library.add(book, chapters: chapters) }
                }
                for b in list { ImportSourceStore.shared.mark(bookID: b.0.id, source: "zip") }
                await MainActor.run {
                    importing = false
                    message = list.isEmpty ? "密码错误或没有可导入的文件" : "已导入 \(list.count) 本"
                }
            } catch {
                await MainActor.run {
                    importing = false
                    message = "导入失败：\(error.localizedDescription)"
                }
            }
        }
    }

    private func autoOpenLastReadIfNeeded() {
        guard settings.autoOpenLastRead, !didAutoOpen else { return }
        didAutoOpen = true
        guard readingBook == nil else { return }
        if let last = library.books.filter({ $0.lastReadAt != nil })
            .max(by: { ($0.lastReadAt ?? .distantPast) < ($1.lastReadAt ?? .distantPast) }) {
            readingBook = last
        }
    }

    private var selectionHeader: some View {
        HStack {
            Text("已选 \(selectedIDs.count) 本").font(.caption).foregroundColor(.secondary)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
    }

    private var selectionBar: some View {
        HStack(spacing: 14) {
            Button(selectedIDs.count == displayedBooks.count ? "取消全选" : "全选") { toggleSelectAll() }
            Spacer()
            Menu("状态") {
                ForEach(ReadingStatus.allCases) { st in
                    Button(st.rawValue) { batchSetStatus(st) }
                }
            }
            Button("收藏") { batchFavorite() }
            Button("标签") { showBatchTagAlert = true }
            Menu("分类") {
                ForEach(categoryStore.categories) { c in
                    Button(categoryStore.path(of: c)) { batchSetCategory(c.id) }
                }
                Divider()
                Button("移除分类") { batchSetCategory(nil) }
            }
            Menu("更多") {
                Button("批量重命名…") { showBatchRename = true }
                Button("繁简互换…") { showScriptDialog = true }
                Button("批量去重") { batchDeduplicate() }
            }
            Button("删除", role: .destructive) { showBatchDeleteConfirm = true }
        }
        .font(.footnote)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private var selectedBooks: [Book] { library.books.filter { selectedIDs.contains($0.id) } }

    private func toggleSelection(_ book: Book) {
        if selectedIDs.contains(book.id) { selectedIDs.remove(book.id) } else { selectedIDs.insert(book.id) }
    }

    private func toggleSelectAll() {
        if selectedIDs.count == displayedBooks.count {
            selectedIDs.removeAll()
        } else {
            selectedIDs = Set(displayedBooks.map(\.id))
        }
    }

    private func batchSetStatus(_ st: ReadingStatus) {
        for b in selectedBooks { library.setStatus(b, st) }
        finishBatch()
    }

    private func batchFavorite() {
        for b in selectedBooks where !b.isFavorite { library.toggleFavorite(b) }
        finishBatch()
    }

    private func batchAddTag() {
        let tag = batchTag.trimmingCharacters(in: .whitespaces)
        guard !tag.isEmpty else { return }
        for var b in selectedBooks where !b.tags.contains(tag) {
            b.tags.append(tag)
            library.update(b)
        }
        batchTag = ""
        finishBatch()
    }

    private func batchDelete() {
        for b in selectedBooks { library.delete(b) }
        finishBatch()
    }

    private func batchSetCategory(_ id: UUID?) {
        for var b in selectedBooks {
            b.categoryID = id
            library.update(b)
        }
        finishBatch()
    }

    private func batchRename() {
        for var b in selectedBooks {
            if batchFind.isEmpty {
                b.title = batchReplace + b.title
            } else {
                b.title = b.title.replacingOccurrences(of: batchFind, with: batchReplace)
            }
            library.update(b)
        }
        batchFind = ""
        batchReplace = ""
        finishBatch()
    }

    private func batchConvertScript(toTraditional: Bool) {
        for b in selectedBooks {
            let text = BookTextService.fullText(of: b)
            let converted = toTraditional ? EncodingDetector.toTraditional(text) : EncodingDetector.toSimplified(text)
            if converted != text {
                try? BookTextService.saveFullText(converted, for: b, library: library)
            }
        }
        finishBatch()
    }

    private func batchDeduplicate() {
        let targets = selectedBooks
        var seen: [String: UUID] = [:]
        var removed = 0
        for b in targets {
            let text = BookTextService.fullText(of: b)
            let h = BookTextService.contentHash(text)
            if seen[h] != nil {
                library.delete(b)
                removed += 1
            } else {
                seen[h] = b.id
            }
        }
        message = "去重完成：删除 \(removed) 本重复的书"
        finishBatch()
    }

    private func finishBatch() {
        selectedIDs.removeAll()
        selectionMode = false
    }

    private var tagChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("全部", selected: tagFilter == nil) { tagFilter = nil }
                ForEach(library.allTags, id: \.self) { tag in
                    chip(tag, selected: tagFilter == tag) {
                        tagFilter = (tagFilter == tag) ? nil : tag
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
    }

    private func chip(_ text: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .font(.caption)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(selected ? palette.brand.opacity(0.18) : (settings.shelfCategoryCoverTransparent ? Color.clear : palette.backgroundSecondary),
                            in: Capsule())
                .foregroundColor(selected ? palette.brand : palette.textPrimary)
        }
        .buttonStyle(.plain)
    }

    private var filterLabel: String {
        if let tag = tagFilter, !tag.isEmpty { return "标签：\(tag)" }
        switch categoryFilter {
        case .all: return "全部"
        case .uncategorized: return "未分类"
        case .category(let id):
            if let c = categoryStore.categories.first(where: { $0.id == id }) { return categoryStore.path(of: c) }
            return "全部"
        }
    }

    private var shelfHeaderBar: some View {
        ZStack {
            shelfFilterRow
            HStack {
                Spacer()
                if settings.shelfTopRightMenu != "关闭" { shelfMoreMenuButton }
            }
        }
        .padding(.horizontal, 16)
    }

    private var shelfSearchField: some View {
        Button { NotificationCenter.default.post(name: .readingoOpenShelfSearch, object: nil) } label: {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundColor(palette.textSecondary)
                Text("搜索").foregroundColor(palette.textSecondary)
                Spacer(minLength: 0)
            }
            .font(.system(size: 16))
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(palette.surface, in: Capsule())
            .overlay(Capsule().stroke(palette.divider.opacity(0.5), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private var shelfMoreMenuButton: some View {
        Menu { shelfMoreMenuItems } label: { shelfMoreButtonLabel }
    }

    private var shelfMoreButtonLabel: some View {
        Image(systemName: "ellipsis")
            .font(.system(size: 15, weight: .semibold))
            .foregroundColor(palette.textPrimary)
            .frame(width: 34, height: 34)
            .background(palette.surface, in: Circle())
            .overlay(Circle().stroke(palette.divider.opacity(0.6), lineWidth: 0.5))
    }

    @ViewBuilder
    private var shelfMoreMenuItems: some View {
        Button { NotificationCenter.default.post(name: .readingoImportBooks, object: nil) } label: { Label("导入图书", systemImage: "plus") }
        Button { NotificationCenter.default.post(name: .readingoShelfSelect, object: nil) } label: { Label("选择", systemImage: "checkmark.circle") }
        Button { NotificationCenter.default.post(name: .readingoOpenCategoryManager, object: nil) } label: { Label("分类管理", systemImage: "folder") }
        Button {
            let k = "shelfShowCategories"
            UserDefaults.standard.set(!UserDefaults.standard.bool(forKey: k), forKey: k)
        } label: { Label(UserDefaults.standard.bool(forKey: "shelfShowCategories") ? "书架上显示分类 ✓" : "书架上显示分类", systemImage: "folder.badge.plus") }
        Button { NotificationCenter.default.post(name: .readingoRandomBook, object: nil) } label: { Label("随机预览", systemImage: "shuffle") }
        Button {
            if let t = AppTheme.all.randomElement() { AppThemeStore.shared.selectedID = t.id }
        } label: { Label("随机主题", systemImage: "paintbrush") }
        Divider()
        Section("书架样式") {
            ForEach(ShelfLayoutMode.allCases) { m in
                Button(m.rawValue) { NotificationCenter.default.post(name: .readingoSetShelfLayout, object: m.rawValue) }
            }
            Button("书架高级配置") { showShelfAdvanced = true }
        }
        Section("文件排序") {
            ForEach(ShelfSort.allCases) { s in
                Button(s.rawValue) { NotificationCenter.default.post(name: .readingoSetShelfSort, object: s.rawValue) }
            }
        }
    }

    private var shelfFilterRow: some View {
        HStack {
            Spacer()
            Button { showFilterPanel = true } label: {
                HStack(spacing: 4) {
                    Text(hasExtraFilters ? "\(filterLabel) · 已筛选" : filterLabel)
                        .font(.system(size: 15, weight: .semibold)).foregroundColor(palette.textPrimary)
                    Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold)).foregroundColor(palette.textPrimary)
                }
            }
            .buttonStyle(.plain)
            Spacer()
        }
        .padding(.top, 2)
        .padding(.bottom, 8)
    }

    private var shelfTitle: some View {
        HStack {
            Text("书架").font(.system(size: settings.topBarStyle == "传统样式" ? 20 : 34, weight: .bold)).foregroundColor(palette.textPrimary)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 4)
    }

    private var todayCard: some View {
        let today = statsStore.stats.daily[ReadingStatsStore.dayKey()] ?? DailyReadingStat()
        let reading = library.books.filter { $0.status == .reading }.count
        return HStack(spacing: 0) {
            todayItem("今日阅读", durationText(today.seconds))
            Divider().frame(height: 30)
            todayItem("翻页", "\(today.pages) 次")
            Divider().frame(height: 30)
            todayItem("在读", "\(reading) 本")
        }
        .padding(.vertical, 12)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(palette.divider.opacity(0.7), lineWidth: 0.5))
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 2)
    }

    private func todayItem(_ title: String, _ value: String) -> some View {
        VStack(spacing: 3) {
            Text(value).font(.headline).foregroundColor(palette.textPrimary)
            Text(title).font(.caption2).foregroundColor(palette.textTertiary)
        }
        .frame(maxWidth: .infinity)
    }

    private func durationText(_ seconds: Double) -> String {
        let mins = Int(seconds) / 60
        if mins < 60 { return "\(mins) 分钟" }
        return "\(mins / 60) 小时 \(mins % 60) 分"
    }

    private var grid: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: settings.shelfGridColumns), spacing: 18) {
                    ForEach(displayedBooks) { book in
                        gridCell(book)
                            .overlay(alignment: .topTrailing) {
                                if selectionMode {
                                    Image(systemName: selectedIDs.contains(book.id) ? "checkmark.circle.fill" : "circle")
                                        .font(.title2)
                                        .foregroundColor(selectedIDs.contains(book.id) ? .accentColor : .secondary)
                                        .padding(4)
                                        .background(.thinMaterial, in: Circle())
                                }
                            }
                            .contentShape(Rectangle())
                            .onTapGesture { handleBookTap(book) }
                            .contextMenu { contextMenu(book) }
                            .id(book.id)
                    }
                }
                .padding(14)
            }
            .overlay(alignment: .trailing) { alphabetIndex(proxy: proxy) }
        }
        .background(palette.background)
    }

    private func alphabetLetter(_ book: Book) -> String {
        if let c = book.title.first {
            let st = String(c).uppercased()
            if st >= "A" && st <= "Z" { return st }
        }
        return "#"
    }

    private func alphabetIndex(proxy: ScrollViewProxy) -> some View {
        let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ#").map(String.init)
        return VStack(spacing: 1) {
            ForEach(letters, id: \.self) { L in
                Button {
                    if let b = displayedBooks.first(where: { alphabetLetter($0) == L }) {
                        proxy.scrollTo(b.id, anchor: .top)
                    }
                } label: {
                    Text(L).font(.system(size: 9, weight: .semibold))
                        .foregroundColor(palette.textTertiary)
                        .frame(width: 18, height: 14)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.trailing, 2)
    }

    private var list: some View {
        List(displayedBooks) { book in
            Button {
                handleBookTap(book)
            } label: {
                HStack {
                    if selectionMode {
                        Image(systemName: selectedIDs.contains(book.id) ? "checkmark.circle.fill" : "circle")
                            .foregroundColor(selectedIDs.contains(book.id) ? .accentColor : .secondary)
                    }
                    listCell(book)
                }
            }
            .buttonStyle(.plain)
            .contextMenu { contextMenu(book) }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(palette.background)
    }

    private var waterfall: some View {
        let books = displayedBooks
        let half = (books.count + 1) / 2
        let left = Array(books.prefix(half))
        let right = Array(books.dropFirst(half))
        return ScrollView {
            HStack(alignment: .top, spacing: 12) {
                LazyVStack(spacing: 14) {
                    ForEach(left) { book in waterfallCell(book) }
                }
                LazyVStack(spacing: 14) {
                    ForEach(right) { book in waterfallCell(book) }
                }
            }
            .padding(14)
        }
        .background(palette.background)
    }

    private func waterfallCell(_ book: Book) -> some View {
        let w = max(110, (UIScreen.main.bounds.width - 42) / 2)
        let h = 150 + CGFloat(abs(book.id.uuidString.hashValue % 70))
        return Button {
            handleBookTap(book)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                BookCoverView(book: book, width: w, height: h)
                    .shadow(color: .black.opacity(0.18), radius: 5, x: 0, y: 3)
                Text(book.title).font(.subheadline).lineLimit(1).foregroundColor(palette.textPrimary)
                Text("\(Int(book.progress * 100))% · \(book.chapterCount) 章")
                    .font(.caption2).foregroundColor(palette.textTertiary)
            }
            .padding(10)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(palette.divider.opacity(0.7), lineWidth: 0.5))
            .overlay(alignment: .topTrailing) {
                if selectionMode {
                    Image(systemName: selectedIDs.contains(book.id) ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                        .foregroundColor(selectedIDs.contains(book.id) ? .accentColor : .secondary)
                        .padding(6)
                }
            }
        }
        .buttonStyle(.plain)
        .contextMenu { contextMenu(book) }
    }

    private var largeList: some View {
        List(displayedBooks) { book in
            Button {
                handleBookTap(book)
            } label: {
                HStack(spacing: 14) {
                    if selectionMode {
                        Image(systemName: selectedIDs.contains(book.id) ? "checkmark.circle.fill" : "circle")
                            .foregroundColor(selectedIDs.contains(book.id) ? .accentColor : .secondary)
                    }
                    BookCoverView(book: book, width: 70, height: 96)
                        .shadow(color: .black.opacity(0.15), radius: 4, x: 0, y: 2)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(book.title).font(.title3.weight(.semibold)).lineLimit(2).foregroundColor(palette.textPrimary)
                        Text("\(book.chapterCount) 章 · \(Int(book.progress * 100))%")
                            .font(.footnote).foregroundColor(palette.textSecondary)
                        if let last = book.lastReadAt {
                            Text(last, style: .date).font(.caption2).foregroundColor(palette.textTertiary)
                        }
                    }
                    if settings.shelfShowLikes && book.isFavorite {
                        Image(systemName: "heart.fill").foregroundColor(.pink)
                    }
                }
                .padding(.vertical, 4)
            }
            .buttonStyle(.plain)
            .contextMenu { contextMenu(book) }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(palette.background)
    }

    private func progressLabel(_ book: Book) -> String {
        if book.progress >= 0.995 { return "已读" }
        if book.progress <= 0.001 { return "未读" }
        return String(format: "%.1f%%", book.progress * 100)
    }

    private func performShelfAction(_ action: String, book: Book) {
        if selectionMode { toggleSelection(book); return }
        switch action {
        case "选择":
            selectionMode = true
            toggleSelection(book)
        case "书籍详情":
            detailBook = book
        default:
            openBookWithAnimation(book)
        }
    }

    private func handleBookTap(_ book: Book) { performShelfAction(settings.shelfClickAction, book: book) }
    private func handleCoverTap(_ book: Book) { performShelfAction(settings.shelfCoverTapAction, book: book) }

    private func openBookWithAnimation(_ book: Book) {
        if settings.shelfOpenCoverAnimation {
            withAnimation(.easeInOut(duration: 0.28)) { openingBook = book }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                openingBook = nil
                readingBook = book
            }
        } else {
            readingBook = book
        }
    }

    private func gridCell(_ book: Book) -> some View {
        let cols = CGFloat(max(2, min(6, settings.shelfGridColumns)))
        let coverW = max(48, (UIScreen.main.bounds.width - 28 - 14 * (cols - 1)) / cols)
        let coverH = coverW * 1.32
        return VStack(spacing: 6) {
            Text(book.title)
                .font(.system(size: 12))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .foregroundColor(palette.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 30, alignment: .top)
            BookCoverView(book: book, width: coverW, height: coverH, cornerRadius: settings.shelfCoverCorner ? 6 : 0)
                .shadow(color: settings.shelfCoverShadow ? .black.opacity(0.18) : .clear, radius: 4, x: 0, y: 2)
                .overlay { Color.clear.contentShape(Rectangle()).onTapGesture { handleCoverTap(book) } }
                .matchedGeometryEffect(id: "cover-\(book.id)", in: coverNS)
            Text(progressLabel(book))
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(palette.brand)
        }
        .frame(maxWidth: .infinity)
    }

    private func listCell(_ book: Book) -> some View {
        HStack(spacing: 12) {
            BookCoverView(book: book, width: 44, height: 60)
            VStack(alignment: .leading, spacing: 4) {
                Text(book.title).font(.headline).lineLimit(1).foregroundColor(palette.textPrimary)
                Text("\(book.chapterCount) 章 · \(Int(book.progress * 100))%")
                    .font(.caption).foregroundColor(palette.textSecondary)
                if let last = book.lastReadAt { Text(last, style: .date).font(.caption2).foregroundColor(palette.textTertiary) }
            }
        }
    }


    // MARK: - Readingo 风格 详情列表 / 极简 / 书脊

    private func byteText(_ n: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: n, countStyle: .file)
    }

    private func extName(_ book: Book) -> String {
        (book.filePath as NSString).pathExtension.uppercased()
    }

    private var detailList: some View {
        List(displayedBooks) { book in
            Button {
                handleBookTap(book)
            } label: {
                HStack(alignment: .top, spacing: 12) {
                    if selectionMode {
                        Image(systemName: selectedIDs.contains(book.id) ? "checkmark.circle.fill" : "circle")
                            .foregroundColor(selectedIDs.contains(book.id) ? .accentColor : .secondary)
                    }
                    BookCoverView(book: book, width: 46, height: 62)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(book.title).font(.subheadline.weight(.semibold)).foregroundColor(palette.textPrimary).lineLimit(2)
                        Text(book.author?.isEmpty == false ? (book.author ?? "") : "未知作者")
                            .font(.caption).foregroundColor(palette.textSecondary)
                        Text("\(book.chapterCount) 章 · \(byteText(book.fileSize)) · \(extName(book))")
                            .font(.caption2).foregroundColor(palette.textTertiary)
                        HStack(spacing: 6) {
                            Text(progressLabel(book)).font(.caption2).foregroundColor(palette.brand)
                            if let last = book.lastReadAt {
                                Text(last, style: .date).font(.caption2).foregroundColor(palette.textTertiary)
                            }
                            if !book.tags.isEmpty {
                                Text(book.tags.prefix(2).joined(separator: " "))
                                    .font(.caption2).foregroundColor(palette.textTertiary)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(.plain)
            .contextMenu { contextMenu(book) }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(palette.background)
    }

    private var minimalList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(displayedBooks) { book in
                    Button {
                        handleBookTap(book)
                    } label: {
                        HStack {
                            Text(book.title).font(.system(size: 15)).foregroundColor(palette.textPrimary).lineLimit(1)
                            Spacer()
                            Text(progressLabel(book)).font(.caption2).foregroundColor(palette.textTertiary)
                        }
                        .padding(.vertical, 10)
                        .padding(.horizontal, 16)
                        .overlay(alignment: .bottom) { Divider().opacity(0.5) }
                    }
                    .buttonStyle(.plain)
                    .contextMenu { contextMenu(book) }
                }
            }
        }
        .background(palette.background)
    }

    private func spineColor(_ book: Book) -> Color {
        var seed = 0
        for s in book.title.unicodeScalars { seed = (seed &* 31 &+ Int(s.value)) & 0x7fffffff }
        return Color(hue: Double(seed % 360) / 360, saturation: 0.45, brightness: 0.68)
    }

    private func spineText(_ title: String) -> String {
        Array(title.prefix(10)).map(String.init).joined(separator: "\n")
    }

    private var spineList: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 8), spacing: 10) {
                ForEach(displayedBooks) { book in
                    Button {
                        handleBookTap(book)
                    } label: {
                        ZStack(alignment: .top) {
                            RoundedRectangle(cornerRadius: 4).fill(spineColor(book))
                            Text(spineText(book.title))
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.white)
                                .multilineTextAlignment(.center)
                                .lineLimit(14)
                                .padding(.vertical, 8)
                                .padding(.horizontal, 2)
                        }
                        .frame(height: 170)
                    }
                    .buttonStyle(.plain)
                    .contextMenu { contextMenu(book) }
                }
            }
            .padding(14)
        }
        .background(palette.background)
    }

    private func markBookRead(_ book: Book) {
        var rec = library.record(for: book) ?? ReadingRecord(bookId: book.id, chapterIndex: 0, pageIndex: 0, charOffset: 0, percent: 0)
        rec.percent = 1.0
        rec.updatedAt = Date()
        library.saveProgress(rec)
    }

    private func markBookUnread(_ book: Book) {
        var rec = library.record(for: book) ?? ReadingRecord(bookId: book.id, chapterIndex: 0, pageIndex: 0, charOffset: 0, percent: 0)
        rec.chapterIndex = 0
        rec.pageIndex = 0
        rec.charOffset = 0
        rec.percent = 0
        rec.updatedAt = Date()
        library.saveProgress(rec)
    }

    @ViewBuilder
    private func contextMenu(_ book: Book) -> some View {
        if settings.shelfLongPressMenu == "关闭" {
            EmptyView()
        } else if settings.shelfLongPressMenu == "精简" {
            Button { readingBook = book } label: { Label("阅读", systemImage: "book") }
            Button { library.toggleFavorite(book) } label: { Label(book.isFavorite ? "取消收藏" : "收藏", systemImage: "star") }
            Button(role: .destructive) { library.delete(book) } label: { Label("删除", systemImage: "trash") }
        } else {
            ShareLink(item: URL(fileURLWithPath: book.filePath)) { Label("分享", systemImage: "square.and.arrow.up") }
            Button { detailBook = book } label: { Label("书籍详情", systemImage: "info.square") }
            Button { contextStatsBook = book } label: { Label("阅读统计", systemImage: "chart.bar") }
            Button { togglePin(book) } label: {
                Label(book.pinned == true ? "取消置顶" : "置顶", systemImage: book.pinned == true ? "pin.slash" : "pin")
            }
            Button { contextRenameText = book.title; contextRenameBook = book } label: { Label("重命名", systemImage: "pencil") }
            Button { contextMoveBook = book } label: { Label("移动", systemImage: "folder") }
            Button { contextCoverBook = book } label: { Label("上传封面", systemImage: "photo") }
            Button { markBookUnread(book) } label: { Label("标为未读", systemImage: "book") }
            Button { markBookRead(book) } label: { Label("标为已读", systemImage: "book.fill") }
            Menu {
                ForEach(1...5, id: \.self) { i in
                    Button(String(repeating: "★", count: i)) {
                        var nb = book
                        nb.rating = (book.rating == i) ? nil : i
                        library.update(nb)
                    }
                }
                if book.rating != nil { Button("清除评分") { var nb = book; nb.rating = nil; library.update(nb) } }
            } label: { Label("评分", systemImage: "star") }
            Divider()
            Button(role: .destructive) { library.delete(book) } label: { Label("从书架删除", systemImage: "trash") }
        }

    }

    private var emptyState: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("书架上没有文件")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(palette.textPrimary)
                Text("您可以使用下面的方法导入文件到书架")
                    .font(.system(size: 14))
                    .foregroundColor(palette.textSecondary)

                emptyImportCard(title: "iCloud 导入",
                                subtitle: "从系统文件应用导入其它应用共享的文件",
                                button: "选择文件") { showImporter = true }
                emptyImportCard(title: "其他应用分享",
                                subtitle: "您可以在其它应用中，点击文件，然后点击分享，在弹出的菜单中选择 TXT阅读器",
                                button: nil, action: nil)
                emptyImportCard(title: "USB 数据线上传",
                                subtitle: "你可以通过 USB 数据线，使用 iTunes 或者其它可以管理 iPhone 手机的工具，将文件同步到 TXT阅读器应用目录下",
                                button: nil, action: nil)

                Text("小贴士：本应用为离线工具，不提供任何在线资源，搜索功能仅搜索你自己导入的文件")
                    .font(.caption2)
                    .foregroundColor(palette.textSecondary)
                    .padding(.top, 2)
            }
            .padding(16)
        }
    }

    private func emptyImportCard(title: String, subtitle: String, button: String?, action: (() -> Void)?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.system(size: 17, weight: .semibold)).foregroundColor(palette.textPrimary)
            Text(subtitle).font(.system(size: 12)).foregroundColor(palette.textSecondary)
            if let button, let action {
                Button(action: action) {
                    Text(button)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(palette.brand, in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
    }

    private func assignImportCategory(_ id: UUID?) {
        for bid in importedIDs {
            if var b = library.books.first(where: { $0.id == bid }) {
                b.categoryID = id
                library.update(b)
            }
        }
        importedIDs = []
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            message = "导入失败：\(error.localizedDescription)"
        case .success(let urls):
            guard !urls.isEmpty else { return }
            importing = true
            Task {
                let service = BookImportService(storage: library.storage)
                var ok = 0, fail = 0
                var lastImported: Book? = nil
                var newBooks: [Book] = []
                for url in urls {
                    if url.pathExtension.lowercased() == "zip" {
                        do {
                            let list = try await service.importZip(from: url)
                            for (book, chapters) in list {
                                await MainActor.run { library.add(book, chapters: chapters) }
                            }
                            newBooks.append(contentsOf: list.map { $0.0 })
                            for b in list { ImportSourceStore.shared.mark(bookID: b.0.id, source: "zip") }
                            ok += list.count
                            if list.isEmpty { fail += 1 }
                        } catch let ze as ZipError where ze == ZipError.passwordRequired {
                            await MainActor.run {
                                pendingZipURL = url
                                zipPassword = ""
                                showZipPasswordPrompt = true
                            }
                        } catch { fail += 1 }
                        continue
                    }
                    do {
                        let (book, chapters) = try await service.importFile(from: url)
                        if settings.importNoDuplicate && library.books.contains(where: { $0.title == book.title }) {
                            fail += 1
                            continue
                        }
                        await MainActor.run {
                            library.add(book, chapters: chapters)
                            lastImported = book
                        }
                        ImportSourceStore.shared.mark(bookID: book.id, source: "other")
                        newBooks.append(book)
                        ok += 1
                    } catch { fail += 1 }
                }
                await MainActor.run {
                    importing = false
                    if fail > 0 { message = "成功 \(ok) 本，失败 \(fail) 本" }
                    if settings.importOpenAfter, let b = lastImported { readingBook = b }
                    if settings.importShowCategory, !newBooks.isEmpty, !categoryStore.categories.isEmpty {
                        importedIDs = newBooks.map { $0.id }
                        showImportCategoryPrompt = true
                    }
                }
            }
        }
    }
}