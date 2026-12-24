import SwiftUI

enum AppRootTab: String, CaseIterable, Identifiable {
    case shelf = "书架"
    case library = "书库"
    case stats = "统计"
    case me = "我的"
    var id: String { rawValue }
}

extension Notification.Name {
    static let readingoShelfSelect = Notification.Name("readingo.shelf.select")
    static let readingoOpenCategoryManager = Notification.Name("readingo.shelf.categoryManager")
    static let readingoSetShelfLayout = Notification.Name("readingo.shelf.layout")
    static let readingoSetShelfSort = Notification.Name("readingo.shelf.sort")
    static let readingoImportBooks = Notification.Name("readingo.shelf.import")
    static let readingoOpenFirstBook = Notification.Name("readingo.shelf.openFirst")
    static let readingoRandomBook = Notification.Name("readingo.shelf.randomBook")
    static let readingoOpenShelfSearch = Notification.Name("readingo.shelf.search")
}

/// Readingo 风格主壳：顶部居中 4 段导航
struct ReadingoShellView: View {
    static func formatSelfTest() {
        let md = "# 第一章 起点\n\n**加粗**文本 [链接](http://x) `code`\n\n# 第二章\n\n正文。"
        let secs = ExtraFormatParsers.markdownSections(md)
        print("FORMAT_TEST md sections:", secs.count, secs.map { $0.0 })
        let fb2 = "<FictionBook><body><section><title><p>第一卷</p></title><p>你好世界&amp;再见。</p></section></body></FictionBook>"
        print("FORMAT_TEST fb2:", ExtraFormatParsers.fb2Text(fb2))
        let html = "<html><head><title>HTML书名</title><meta name=\"author\" content=\"张三\"></head><body><h1>第一章 开始</h1><p>内容一</p><h2>第二章 继续</h2><p>内容二</p><script>var a=1</script></body></html>"
        print("FORMAT_TEST html title:", EpubParser.htmlDocumentTitle(html) ?? "nil", "author:", EpubParser.htmlMetaAuthor(html) ?? "nil")
        let hs = EpubParser.htmlHeadingSections(html)
        print("FORMAT_TEST html sections:", hs.count, hs.map { $0.0 })
        print("FORMAT_TEST html text:", String(EpubParser.htmlToText(html).prefix(100)))
        let rtf = "{\\rtf1\\ansi \\b Hello RTF\\b0 \\par Second line}"
        if let d = rtf.data(using: .utf8), let t = ExtraFormatParsers.rtfText(data: d) { print("FORMAT_TEST rtf:", t) }
    }


    @State private var tab: AppRootTab = .shelf
    @State private var showShelfSearch = false
    @State private var debugShowReaderSettings = false
    @State private var debugShowAppearance = false
    @State private var debugShowSoftware = false
    @State private var debugShowAdvanced = false
    @State private var debugShowStorage = false
    @Environment(\.appPalette) private var palette
    @EnvironmentObject private var settings: ReaderSettings
    @State private var showMoreLegacy = false

    var body: some View {
        Group {
            switch tab {
            case .shelf: BookshelfView()
            case .library: LibraryHubView()
            case .stats: StatsTabView()
            case .me: MeHubView()
            }
        }
        .background(palette.background.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomTabBar }
        .sheet(isPresented: $showShelfSearch) { ShelfSearchSheet() }
        .onReceive(NotificationCenter.default.publisher(for: .readingoOpenShelfSearch)) { _ in showShelfSearch = true }
        .sheet(isPresented: $debugShowSoftware) { NavigationStack { SettingsView() } }
        .sheet(isPresented: $debugShowAdvanced) { NavigationStack { AdvancedSettingsView() } }
        .sheet(isPresented: $debugShowStorage) { NavigationStack { StorageCleanView() } }
        .sheet(isPresented: $debugShowAppearance) {
            NavigationStack { AppThemeSettingsView() }
        }
        .sheet(isPresented: $debugShowReaderSettings) {
            NavigationStack {
                ReaderSettingsContent()
                    .navigationTitle("阅读设置")
                    .navigationBarTitleDisplayMode(.inline)
            }
        }
        .onAppear {
            let a = ProcessInfo.processInfo.arguments
            if settings.themeRandomOnLaunch {
                let pool = settings.themeRandomScope == "全部分类" ? AppTheme.all : AppTheme.all.filter { $0.title == settings.themeRandomScope }
                if let t = (pool.isEmpty ? AppTheme.all : pool).randomElement() {
                    AppThemeStore.shared.selectedID = t.id
                }
            }
            if let i = a.firstIndex(of: "-appTheme"), i + 1 < a.count { AppThemeStore.shared.selectedID = a[i + 1] }
            if a.contains("-formatSelfTest") { Self.formatSelfTest() }
            if a.contains("-fullSelfTest") { SelfTest.runAll() }
            if let i = a.firstIndex(of: "-startTab"), i + 1 < a.count {
                switch a[i + 1] {
                case "shelf", "书架": tab = .shelf
                case "library", "书库": tab = .library
                case "stats", "统计": tab = .stats
                case "me", "我的": tab = .me
                default: break
                }
            }
            if let i = a.firstIndex(of: "-startSettings"), i + 1 < a.count, a[i + 1] == "software" {
                debugShowSoftware = true
            }
            if let i = a.firstIndex(of: "-startSettings"), i + 1 < a.count, a[i + 1] == "advanced" {
                debugShowAdvanced = true
            }
            if let i = a.firstIndex(of: "-startSettings"), i + 1 < a.count, a[i + 1] == "storage" {
                debugShowStorage = true
            }
            if let i = a.firstIndex(of: "-startSettings"), i + 1 < a.count, a[i + 1] == "reader" {
                debugShowReaderSettings = true
            }
            if let i = a.firstIndex(of: "-startSettings"), i + 1 < a.count, a[i + 1] == "appearance" {
                debugShowAppearance = true
            }
            if let i = a.firstIndex(of: "-shelfCover"), i + 1 < a.count {
                UserDefaults.standard.set(a[i + 1], forKey: "shelfDefaultCover")
            }
            if a.contains("-openBook") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    NotificationCenter.default.post(name: .readingoOpenFirstBook, object: nil)
                }
            }
        }
    }

    private var hiddenTabs: [String] { settings.tabHiddenItems.split(separator: ",").map(String.init) }
    private var tabFontSize: CGFloat { settings.tabIconSize == "大" ? 17 : (settings.tabIconSize == "小" ? 13 : 15) }
    private func tabSymbol(_ t: AppRootTab) -> String {
        switch t {
        case .shelf: return "book"
        case .library: return "tray.full"
        case .stats: return "chart.bar"
        case .me: return "person"
        }
    }

    private var topBar: some View { EmptyView() }

    private var bottomTabBar: some View {
        HStack(spacing: 4) {
            ForEach(AppRootTab.allCases.filter { !hiddenTabs.contains($0.rawValue) }) { t in
                Button { tab = t } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tabSymbol(t)).font(.system(size: 20))
                        if settings.tabShowText {
                            Text(t.rawValue).font(.system(size: 11, weight: tab == t ? .semibold : .regular))
                        }
                    }
                    .foregroundColor(tab == t ? palette.brand : palette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(tab == t ? palette.brand.opacity(0.12) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(palette.divider.opacity(0.5), lineWidth: 0.5))
        .shadow(color: Color.black.opacity(0.08), radius: 10, x: 0, y: 2)
        .padding(.horizontal, 12)
        .padding(.bottom, 2)
        .padding(.top, 2)
    }

    private var shelfBar: some View {
        HStack(spacing: 8) {
            Button { showShelfSearch = true } label: {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundColor(palette.textSecondary)
                    Text("搜索").foregroundColor(palette.textSecondary)
                    Spacer(minLength: 0)
                }
                .font(.system(size: 15))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(palette.surface, in: Capsule())
                .overlay(Capsule().stroke(palette.divider.opacity(0.6), lineWidth: 0.5))
            }
            .buttonStyle(.plain)

            if settings.shelfTopRightMenu != "关闭" {
                if settings.topBarDropdownStyle == "传统样式" {
                    Button { showMoreLegacy = true } label: { moreButtonLabel }
                        .buttonStyle(.plain)
                } else {
                    Menu { shelfMoreMenuItems } label: { moreButtonLabel }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 4)
        .confirmationDialog("更多", isPresented: $showMoreLegacy, titleVisibility: .visible) {
            legacyMoreItems
        }
    }

    private var moreButtonLabel: some View {
        Image(systemName: "ellipsis")
            .font(.system(size: 15, weight: .semibold))
            .foregroundColor(palette.textPrimary)
            .frame(width: 34, height: 34)
            .background(palette.surface, in: Circle())
            .overlay(Circle().stroke(palette.divider.opacity(0.6), lineWidth: 0.5))
    }

    @ViewBuilder
    private var legacyMoreItems: some View {
        Button("导入图书") { NotificationCenter.default.post(name: .readingoImportBooks, object: nil) }
        Button("选择") { NotificationCenter.default.post(name: .readingoShelfSelect, object: nil) }
        Button("分类管理") { NotificationCenter.default.post(name: .readingoOpenCategoryManager, object: nil) }
        Button("书架上显示分类") {
            let k = "shelfShowCategories"
            UserDefaults.standard.set(!UserDefaults.standard.bool(forKey: k), forKey: k)
        }
        Button("随机预览") { NotificationCenter.default.post(name: .readingoRandomBook, object: nil) }
        Button("随机主题") { if let t = AppTheme.all.randomElement() { AppThemeStore.shared.selectedID = t.id } }
        ForEach(ShelfLayoutMode.allCases) { m in
            Button("书架样式：\(m.rawValue)") { NotificationCenter.default.post(name: .readingoSetShelfLayout, object: m.rawValue) }
        }
        ForEach(ShelfSort.allCases) { s in
            Button("排序：\(s.rawValue)") { NotificationCenter.default.post(name: .readingoSetShelfSort, object: s.rawValue) }
        }
        Button("取消", role: .cancel) {}
    }

    @ViewBuilder
    private var shelfMoreMenuItems: some View {
        if settings.shelfTopRightMenu == "关闭" {
            EmptyView()
        } else if settings.shelfTopRightMenu == "精简" {
            Button { NotificationCenter.default.post(name: .readingoImportBooks, object: nil) } label: { Label("导入图书", systemImage: "plus") }
            Button { NotificationCenter.default.post(name: .readingoShelfSelect, object: nil) } label: { Label("选择", systemImage: "checkmark.circle") }
            Button { NotificationCenter.default.post(name: .readingoOpenCategoryManager, object: nil) } label: { Label("分类管理", systemImage: "folder") }
        } else {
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
        }
        Section("文件排序") {
            ForEach(ShelfSort.allCases) { s in
                Button(s.rawValue) { NotificationCenter.default.post(name: .readingoSetShelfSort, object: s.rawValue) }
            }
        }
        }

    }
}

/// 书库 tab：Readingo 「书库」页的分组列表
struct LibraryHubView: View {
    @Environment(\.appPalette) private var palette
    @EnvironmentObject var library: LibraryStore
    @ObservedObject private var categoryStore = CategoryStore.shared
    @ObservedObject private var noteStore = NoteStore.shared
    @ObservedObject private var highlightStore = HighlightStore.shared

    private var authorCount: Int {
        Set(library.books.compactMap { $0.author?.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }).count
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("书库")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundColor(palette.textPrimary)
                        .padding(.top, 4)

                    hubGroup("下载") {
                        NavigationLink { MyDownloadsView() } label: { hubRow("我的下载", "arrow.down.circle", "") }
                    }
                    hubGroup("导入") {
                        NavigationLink { ICloudView() } label: { hubRow("从 iCloud 导入", "icloud.and.arrow.down", "") }
                        NavigationLink { WebDAVHomeView() } label: { hubRow("WebDAV 服务", "wifi", "") }
                        NavigationLink { OPDSHomeView() } label: { hubRow("OPDS 书库", "globe", "") }
                    }
                    hubGroup("内容") {
                        NavigationLink { NotesListView() } label: { hubRow("笔记", "note.text", "\(noteStore.notes.count + highlightStore.highlights.count)") }
                        NavigationLink { ReadingStatsDetailView() } label: { hubRow("统计详情", "chart.bar", "") }
                        NavigationLink { ReadingReportView() } label: { hubRow("年度阅读报告", "calendar", "") }
                    }
                    hubGroup("资源") {
                        NavigationLink { FilesView() } label: { hubRow("文件", "doc", "\(library.books.count)") }
                        NavigationLink { CategoryManagementView() } label: { hubRow("分类", "folder", "\(categoryStore.categories.count)") }
                        NavigationLink { TagListView() } label: { hubRow("标签", "tag", "\(library.allTags.count)") }
                        NavigationLink { AuthorListView() } label: { hubRow("作者", "person", "\(authorCount)") }
                        NavigationLink { FontSettingsView() } label: { hubRow("字体", "a.square.fill", "") }
                        NavigationLink { ThemeManagerView() } label: { hubRow("阅读主题", "paintbrush", "") }
                    }
                    hubGroup("其他") {
                        NavigationLink { TrashView() } label: { hubRow("回收站", "trash", "\(library.trash.count)") }
                    }
                    hubGroup("工具") {
                        NavigationLink { TXToolsView() } label: { hubRow("TXT 工具", "wrench.and.screwdriver", "") }
                        NavigationLink { BookMergeView() } label: { hubRow("书籍合并", "arrow.triangle.merge", "") }
                        NavigationLink { ThemeEditorView(original: nil) } label: { hubRow("新建主题", "plus.circle", "") }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
            }
            .background(palette.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    @ViewBuilder
    private func hubGroup<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 13)).foregroundColor(palette.textTertiary).padding(.leading, 4)
            VStack(spacing: 0) { content() }
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 16))
        }
    }

    private func hubRow(_ title: String, _ icon: String, _ count: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundColor(palette.brand).font(.system(size: 15)).frame(width: 22)
            Text(title).font(.system(size: 16)).foregroundColor(palette.textPrimary)
            Spacer()
            if !count.isEmpty { Text(count).font(.system(size: 14)).foregroundColor(palette.textTertiary) }
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundColor(palette.textTertiary.opacity(0.6))
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { Rectangle().fill(palette.divider.opacity(0.35)).frame(height: 0.5).padding(.leading, 48) }
    }
}

/// 统计 tab
struct StatsTabView: View {
    var body: some View { ReadingoStatsView() }
}

/// 我的 tab：Readingo 「我的」页的分组
struct MeHubView: View {
    @Environment(\.appPalette) private var palette

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("我的")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundColor(palette.textPrimary)
                        .padding(.top, 4)

                    NavigationLink { AboutView() } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "crown").foregroundColor(palette.brand).font(.system(size: 18))
                            Text("专业版").font(.system(size: 17, weight: .semibold)).foregroundColor(palette.textPrimary)
                            Spacer()
                            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundColor(palette.textTertiary.opacity(0.6))
                        }
                        .padding(16)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)

                    meGroup("设置") {
                        NavigationLink { AppThemeSettingsView() } label: { meRow("外观设置", "paintpalette") }
                        NavigationLink { ReaderSettingsContent().navigationTitle("阅读设置") } label: { meRow("阅读设置", "text.book.closed") }
                        NavigationLink { SettingsView() } label: { meRow("软件设置", "gear") }
                        NavigationLink { AdvancedSettingsView() } label: { meRow("高级设置", "slider.horizontal.3", pro: true) }
                    }
                    meGroup("系统") {
                        NavigationLink { SettingsView() } label: { meRow("备份与恢复", "arrow.triangle.2.circlepath") }
                        NavigationLink { StorageCleanView() } label: { meRow("存储空间整理", "internaldrive") }
                        NavigationLink { ReadingReportView() } label: { meRow("年度阅读报告", "calendar") }
                    }
                    meGroup("其它") {
                        NavigationLink { LabView() } label: { meRow("实验室", "flask") }
                        NavigationLink { ReadingStatsDetailView() } label: { meRow("阅读统计", "chart.bar") }
                        NavigationLink { AboutView() } label: { meRow("关于", "info.circle") }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
            }
            .background(palette.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    @ViewBuilder
    private func meGroup<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 13)).foregroundColor(palette.textTertiary).padding(.leading, 4)
            VStack(spacing: 0) { content() }
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 16))
        }
    }

    private func meRow(_ title: String, _ icon: String, pro: Bool = false) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundColor(palette.brand).font(.system(size: 15)).frame(width: 22)
            Text(title).font(.system(size: 16)).foregroundColor(palette.textPrimary)
            Spacer()
            if pro {
                Text("PRO").font(.system(size: 10, weight: .bold)).foregroundColor(.white)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(palette.brand, in: Capsule())
            }
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundColor(palette.textTertiary.opacity(0.6))
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { Rectangle().fill(palette.divider.opacity(0.35)).frame(height: 0.5).padding(.leading, 48) }
    }
}

/// 关于页
struct AboutView: View {
    @Environment(\.appPalette) private var palette

    var body: some View {
        List {
            Section {
                VStack(spacing: 8) {
                    Image(systemName: "book.closed.fill").font(.system(size: 46)).foregroundColor(palette.brand)
                    Text("TXT阅读器").font(.title3.bold()).foregroundColor(palette.textPrimary)
                    Text("v1.0").font(.caption).foregroundColor(palette.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }
            Section {
                Text("用户协议").foregroundColor(palette.textPrimary)
                Text("隐私协议").foregroundColor(palette.textPrimary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("关于")
    }
}

/// 书架顶部搜索框弹出的搜索页
enum ShelfSearchType: String, CaseIterable, Identifiable {
    case all = "全部"
    case name = "书名"
    case category = "分类"
    case author = "作者"
    case tag = "标签"
    case note = "笔记"
    case review = "书评"
    case intro = "简介"
    case role = "角色"
    var id: String { rawValue }
}

struct ShelfSearchSheet: View {
    @EnvironmentObject var library: LibraryStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appPalette) private var palette
    @ObservedObject private var searchCategoryStore = CategoryStore.shared
    @State private var selectMode = false
    @State private var selectedIDs: Set<UUID> = []
    @State private var showSearchDeleteConfirm = false
    @State private var shareZip: SharedZip?
    @State private var zipError: String?
    @State private var query = ""
    @State private var searchType: ShelfSearchType = .name
    @State private var readingBook: Book?
    @State private var history: [String] = UserDefaults.standard.stringArray(forKey: "shelfSearchHistory") ?? []

    private func matches(_ book: Book, _ q: String) -> Bool {
        switch searchType {
        case .all:
            return book.title.localizedCaseInsensitiveContains(q)
                || (book.author ?? "").localizedCaseInsensitiveContains(q)
                || book.tags.contains { $0.localizedCaseInsensitiveContains(q) }
                || (book.review ?? "").localizedCaseInsensitiveContains(q)
                || (book.summary ?? "").localizedCaseInsensitiveContains(q)
        case .name:
            return book.title.localizedCaseInsensitiveContains(q)
        case .author:
            return (book.author ?? "").localizedCaseInsensitiveContains(q)
        case .category:
            if let cid = book.categoryID,
               let c = CategoryStore.shared.categories.first(where: { $0.id == cid }) {
                return CategoryStore.shared.path(of: c).localizedCaseInsensitiveContains(q)
            }
            return false
        case .tag:
            return book.tags.contains { $0.localizedCaseInsensitiveContains(q) }
        case .note:
            if NoteStore.shared.notes.contains(where: { $0.bookId == book.id && ($0.quote + $0.comment).localizedCaseInsensitiveContains(q) }) { return true }
            return HighlightStore.shared.highlights.contains(where: { $0.bookId == book.id && ($0.quote + $0.note).localizedCaseInsensitiveContains(q) })
        case .review:
            return (book.review ?? "").localizedCaseInsensitiveContains(q)
        case .intro:
            return (book.summary ?? "").localizedCaseInsensitiveContains(q) || (book.review ?? "").localizedCaseInsensitiveContains(q)
        case .role:
            return (book.roles ?? []).contains { $0.name.localizedCaseInsensitiveContains(q) }
        }
    }

    private func searchByteText(_ b: Book) -> String {
        ByteCountFormatter.string(fromByteCount: b.fileSize, countStyle: .file)
    }

    private func searchDateText(_ d: Date) -> String? {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.string(from: d)
    }

    private func searchProgressText(_ b: Book) -> String {
        if b.progress >= 0.995 { return "已读" }
        if b.progress <= 0.001 { return "未读" }
        return String(format: "%.1f%%", b.progress * 100)
    }

    private var isQueryEmpty: Bool { query.trimmingCharacters(in: .whitespaces).isEmpty }

    private func pushHistory(_ q: String) {
        let t = q.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return }
        var h = history.filter { $0 != t }
        h.insert(t, at: 0)
        if h.count > 12 { h = Array(h.prefix(12)) }
        history = h
        UserDefaults.standard.set(h, forKey: "shelfSearchHistory")
    }

    private var selectedSearchBooks: [Book] { library.books.filter { selectedIDs.contains($0.id) } }

    private func toggleSearchSelection(_ book: Book) {
        if selectedIDs.contains(book.id) { selectedIDs.remove(book.id) } else { selectedIDs.insert(book.id) }
    }

    private func deleteSearchSelection() {
        for b in selectedSearchBooks { library.delete(b) }
        selectedIDs.removeAll()
        selectMode = false
    }

    private func moveSearchSelection(to id: UUID?) {
        for var b in selectedSearchBooks { b.categoryID = id; library.update(b) }
    }

    private func compressAndShare() {
        let books = selectedSearchBooks
        guard !books.isEmpty else { return }
        let dest = FileManager.default.temporaryDirectory.appendingPathComponent("TXTReader-\(books.count)本.zip")
        do {
            let files: [(name: String, url: URL)] = books.map { b in
                let ext = (b.filePath as NSString).pathExtension
                let safeTitle = b.title.replacingOccurrences(of: "/", with: "_")
                let name = safeTitle + "." + (ext.isEmpty ? "txt" : ext)
                return (name, URL(fileURLWithPath: b.filePath))
            }
            try SimpleZip.makeZip(files: files, to: dest)
            shareZip = SharedZip(url: dest)
        } catch {
            zipError = error.localizedDescription
        }
    }

    private var searchActionBar: some View {
        HStack(spacing: 8) {
            Button(selectMode ? "取消" : "选择") {
                selectMode.toggle()
                if !selectMode { selectedIDs.removeAll() }
            }
            .frame(maxWidth: .infinity)
            Menu("移动") {
                ForEach(searchCategoryStore.categories) { c in
                    Button(searchCategoryStore.path(of: c)) { moveSearchSelection(to: c.id) }
                }
                Divider()
                Button("移除分类") { moveSearchSelection(to: nil) }
            }
            .frame(maxWidth: .infinity)
            .disabled(selectedIDs.isEmpty)
            Button("删除") { showSearchDeleteConfirm = true }
                .frame(maxWidth: .infinity)
                .disabled(selectedIDs.isEmpty)
            Button("压缩分享") { compressAndShare() }
                .frame(maxWidth: .infinity)
                .disabled(selectedIDs.isEmpty)
        }
        .font(.system(size: 15, weight: .medium))
        .padding(.vertical, 12)
        .padding(.horizontal, 8)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(palette.divider.opacity(0.4), lineWidth: 0.5))
        .padding(.horizontal, 12)
        .padding(.bottom, 4)
    }

    private var results: [Book] {
        let q = query.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return library.books }
        return library.books.filter { matches($0, q) }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(ShelfSearchType.allCases) { t in
                            Button { searchType = t } label: {
                                Text(t.rawValue)
                                    .font(.system(size: 13, weight: searchType == t ? .semibold : .regular))
                                    .foregroundColor(searchType == t ? .white : palette.textSecondary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(searchType == t ? palette.brand : palette.backgroundSecondary, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }

                if isQueryEmpty {
                    if !history.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("搜索历史").font(.system(size: 16, weight: .semibold)).foregroundColor(palette.textPrimary)
                                Spacer()
                                Button("清空") {
                                    history = []
                                    UserDefaults.standard.set([String](), forKey: "shelfSearchHistory")
                                }
                                .font(.system(size: 12)).foregroundColor(palette.textSecondary)
                            }
                            ForEach(history, id: \.self) { h in
                                Button { query = h } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: "clock").font(.system(size: 12)).foregroundColor(palette.textTertiary)
                                        Text(h).font(.system(size: 15)).foregroundColor(palette.textPrimary)
                                        Spacer()
                                    }
                                    .padding(.vertical, 6)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                        Spacer(minLength: 0)
                    }
                } else {
                    Text("找到 \(results.count) 本书")
                        .font(.system(size: 13)).foregroundColor(palette.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 4)
                List(results) { book in
                    Button {
                        if selectMode { toggleSearchSelection(book) }
                        else { pushHistory(query); readingBook = book }
                    } label: {
                        HStack(alignment: .top, spacing: 10) {
                            if selectMode {
                                Image(systemName: selectedIDs.contains(book.id) ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 22))
                                    .foregroundColor(selectedIDs.contains(book.id) ? palette.brand : palette.textTertiary)
                                    .padding(.top, 18)
                            }
                            BookCoverView(book: book, width: 46, height: 62, cornerRadius: 4)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(book.title).font(.system(size: 16, weight: .medium)).foregroundColor(palette.textPrimary).lineLimit(2)
                                HStack(spacing: 2) {
                                    ForEach(1...5, id: \.self) { i in
                                        Image(systemName: "star.fill").font(.system(size: 9)).foregroundColor(i <= (book.rating ?? 0) ? palette.brand.opacity(0.8) : palette.brand.opacity(0.3))
                                    }
                                }
                                HStack(spacing: 6) {
                                    Text(searchByteText(book)).font(.system(size: 11)).foregroundColor(palette.textTertiary)
                                    Text((book.filePath as NSString).pathExtension.uppercased()).font(.system(size: 11)).foregroundColor(palette.textTertiary)
                                    if let d = searchDateText(book.addedAt) { Text(d).font(.system(size: 11)).foregroundColor(palette.textTertiary) }
                                }
                            }
                            Spacer()
                            Text(searchProgressText(book)).font(.system(size: 12)).foregroundColor(palette.brand)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
                }
            .safeAreaInset(edge: .bottom) { searchActionBar }
            .confirmationDialog("删除选中的 \(selectedIDs.count) 本书？", isPresented: $showSearchDeleteConfirm, titleVisibility: .visible) {
                Button("删除", role: .destructive) { deleteSearchSelection() }
                Button("取消", role: .cancel) {}
            }
            .sheet(item: $shareZip) { z in
                VStack(spacing: 14) {
                    Image(systemName: "doc.zipper").font(.system(size: 44)).foregroundColor(palette.brand).padding(.top, 18)
                    Text(z.url.lastPathComponent).font(.system(size: 15, weight: .semibold)).foregroundColor(palette.textPrimary)
                    Text("已压缩 \(selectedIDs.count) 本书").font(.system(size: 13)).foregroundColor(palette.textSecondary)
                    ShareLink(item: z.url) {
                        Label("分享压缩包", systemImage: "square.and.arrow.up")
                            .font(.system(size: 16, weight: .semibold)).foregroundColor(.white)
                            .frame(maxWidth: .infinity).padding(.vertical, 12)
                            .background(palette.brand, in: RoundedRectangle(cornerRadius: 12))
                    }
                    Button("完成") { shareZip = nil }.foregroundColor(palette.textSecondary)
                }
                .padding(.horizontal, 16)
                .presentationDetents([.height(300)])
            }
            .alert("压缩失败", isPresented: Binding(get: { zipError != nil }, set: { if !$0 { zipError = nil } })) {
                Button("好") { zipError = nil }
            } message: { Text(zipError ?? "") }
            .searchable(text: $query, prompt: "搜索")
            .onSubmit(of: .search) { pushHistory(query) }
            .navigationTitle("搜索")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } } }
            .fullScreenCover(item: $readingBook) { book in
                ReaderContainerView(book: book)
            }
        }
    }
}

struct SharedZip: Identifiable {
    let id = UUID()
    let url: URL
}