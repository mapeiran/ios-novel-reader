import SwiftUI

enum AppRootTab: String, CaseIterable, Identifiable {
    case shelf = "书架"
    case library = "书库"
    case stats = "统计"
    case me = "我的"
    var id: String { rawValue }
}

/// Readingo 风格主壳：顶部居中 4 段导航
struct ReadingoShellView: View {
    @State private var tab: AppRootTab = .shelf
    @Environment(\.appPalette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Group {
                switch tab {
                case .shelf: BookshelfView()
                case .library: LibraryHubView()
                case .stats: StatsTabView()
                case .me: MeHubView()
                }
            }
        }
        .background(palette.background.ignoresSafeArea())
    }

    private var topBar: some View {
        HStack {
            Spacer(minLength: 0)
            HStack(spacing: 2) {
                ForEach(AppRootTab.allCases) { t in
                    Button { tab = t } label: {
                        Text(t.rawValue)
                            .font(.system(size: 15, weight: tab == t ? .semibold : .regular))
                            .foregroundColor(tab == t ? palette.brand : palette.textPrimary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(tab == t ? palette.backgroundSecondary : Color.clear, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(palette.surface, in: Capsule())
            .overlay(Capsule().stroke(palette.divider.opacity(0.6), lineWidth: 0.5))
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
    }
}

/// 书库 tab：Readingo 「书库」页的分组列表
struct LibraryHubView: View {
    @Environment(\.appPalette) private var palette
    @EnvironmentObject var library: LibraryStore

    var body: some View {
        NavigationStack {
            List {
                Section("导入") {
                    NavigationLink { ICloudView() } label: { hubRow("从 iCloud 导入", "icloud.and.arrow.down") }
                    NavigationLink { WebDAVHomeView() } label: { hubRow("WebDAV 服务", "wifi") }
                    NavigationLink { OPDSHomeView() } label: { hubRow("OPDS 书库", "globe") }
                }
                Section("内容") {
                    NavigationLink { ReadingStatsDetailView() } label: { hubRow("统计详情", "chart.bar") }
                    NavigationLink { ReadingReportView() } label: { hubRow("年度阅读报告", "calendar") }
                }
                Section("资源") {
                    NavigationLink { CategoryManagementView() } label: { hubRow("分类", "folder") }
                    NavigationLink { TagListView() } label: { hubRow("标签", "tag") }
                    NavigationLink { AuthorListView() } label: { hubRow("作者", "person") }
                    NavigationLink { FontSettingsView() } label: { hubRow("字体", "textformat") }
                    NavigationLink { ThemeManagerView() } label: { hubRow("阅读主题", "paintbrush") }
                }
                Section("工具") {
                    NavigationLink { TXToolsView() } label: { hubRow("TXT 工具", "wrench.and.screwdriver") }
                    NavigationLink { BookMergeView() } label: { hubRow("书籍合并", "arrow.triangle.merge") }
                    NavigationLink { ThemeEditorView(original: nil) } label: { hubRow("新建主题", "plus.circle") }
                }
            }
            .scrollContentBackground(.hidden)
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("书库")
        }
    }

    private func hubRow(_ title: String, _ icon: String) -> some View {
        Label(title, systemImage: icon).foregroundColor(palette.textPrimary)
    }
}

/// 统计 tab
struct StatsTabView: View {
    var body: some View {
        NavigationStack {
            ReadingStatsDetailView()
        }
    }
}

/// 我的 tab：Readingo 「我的」页的简化版
struct MeHubView: View {
    @Environment(\.appPalette) private var palette

    var body: some View {
        NavigationStack {
            List {
                Section("设置") {
                    NavigationLink { AppThemeSettingsView() } label: { Label("外观设置", systemImage: "paintpalette") }
                    NavigationLink { ReaderSettingsContent().navigationTitle("阅读设置") } label: { Label("阅读设置", systemImage: "text.book.closed") }
                    NavigationLink { SettingsView() } label: { Label("软件设置", systemImage: "gear") }
                    NavigationLink { LabView() } label: { Label("实验室", systemImage: "flask") }
                }
                Section("系统") {
                    NavigationLink { SettingsView() } label: { Label("备份与恢复", systemImage: "arrow.triangle.2.circlepath") }
                    NavigationLink { ReadingReportView() } label: { Label("年度阅读报告", systemImage: "calendar") }
                }
                Section("其它") {
                    NavigationLink { ReadingStatsDetailView() } label: { Label("阅读统计", systemImage: "chart.bar") }
                    NavigationLink { BookSettingsView(bookID: UUID()) } label: { Label("单本设置（需从书内进入）", systemImage: "slider.horizontal.3") }
                }
            }
            .scrollContentBackground(.hidden)
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("我的")
        }
    }
}
