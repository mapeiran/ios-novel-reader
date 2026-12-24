import SwiftUI

/// Readingo iPhone 风格 4-tab 筛选面板（分类 / 标签 / 作者 / 筛选）
struct ShelfFilterPanel: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appPalette) private var palette
    @EnvironmentObject var library: LibraryStore
    @ObservedObject private var categoryStore = CategoryStore.shared

    @Binding var categoryFilter: ShelfCategoryFilter
    @Binding var tagFilter: String?
    @Binding var authorFilter: String?
    @Binding var filterProgress: String
    @Binding var filterSize: String
    @Binding var filterFormat: String
    @Binding var filterWordCount: String
    @Binding var filterConditionMode: String
    @Binding var filterRating: String
    @Binding var quickFilter: String

    @State private var tab = 0
    @State private var showCategoryManager = false
    @State private var condItem: CondSheetItem?
    @State private var condSelection = ""
    @State private var categorySearch = ""
    @State private var showSystemConfig = false
    @ObservedObject private var systemCategoryStore = SystemCategoryStore.shared

    private let tabNames = ["分类", "标签", "作者", "筛选"]

    private var authorList: [String] {
        Array(Set(library.books.compactMap { $0.author?.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty })).sorted()
    }

    private var categoryDisplayLabel: String {
        switch categoryFilter {
        case .all: return "全部分类"
        case .uncategorized: return "未分类"
        case .category(let id):
            if let c = categoryStore.categories.first(where: { $0.id == id }) { return categoryStore.path(of: c) }
            return "全部分类"
        }
    }

    private var hasAnyFilter: Bool {
        if case .all = categoryFilter {} else { return true }
        return tagFilter != nil || authorFilter != nil
            || filterProgress != "全部" || filterSize != "全部" || filterFormat != "全部" || filterWordCount != "全部" || filterRating != "全部"
            || !quickFilter.isEmpty
    }

    private func clearAll() {
        categoryFilter = .all
        tagFilter = nil
        authorFilter = nil
        filterProgress = "全部"
        filterSize = "全部"
        filterFormat = "全部"
        filterWordCount = "全部"
        filterRating = "全部"
        quickFilter = ""
        filterConditionMode = "全部满足"
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                tabBar
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        switch tab {
                        case 0: categoryTab
                        case 1: tagTab
                        case 2: authorTab
                        default: conditionTab
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 24)
                }
            }
            .background(palette.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showCategoryManager) { NavigationStack { CategoryManagementView() } }
            .sheet(isPresented: $showSystemConfig) { SystemCategoryConfigView() }
            .sheet(item: $condItem) { item in
                ConditionPickerSheet(title: item.title, options: item.options, selection: $condSelection) {
                    applyCond(item.field)
                }
                .presentationDetents([.height(340)])
                .presentationDragIndicator(.visible)
            }
        }
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(Array(tabNames.enumerated()), id: \.offset) { i, name in
                Button { tab = i } label: {
                    Text(name)
                        .font(.system(size: 14, weight: tab == i ? .semibold : .regular))
                        .foregroundColor(tab == i ? .white : palette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(tab == i ? palette.brand : Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(palette.backgroundSecondary, in: Capsule())
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 6)
    }

    // MARK: - 分类

    private var categoryTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").font(.system(size: 13)).foregroundColor(palette.textSecondary)
                TextField("搜索分类", text: $categorySearch).font(.system(size: 15))
                if !categorySearch.isEmpty {
                    Button { categorySearch = "" } label: { Image(systemName: "xmark.circle.fill").foregroundColor(palette.textTertiary) }
                        .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(palette.surface, in: Capsule())
            HStack {
                Text("系统分类").font(.system(size: 13)).foregroundColor(palette.textTertiary)
                Spacer()
                Button("系统分类配置") { showSystemConfig = true }
                    .font(.system(size: 12)).foregroundColor(palette.brand)
            }
            VStack(spacing: 0) {
                categoryRow("全部", library.books.count) { categoryFilter = .all; tagFilter = nil; authorFilter = nil; quickFilter = ""; dismiss() }
                ForEach(systemCategoryStore.visible) { key in
                    categoryRow(key.title, systemCategoryCount(key)) { selectSystemCategory(key) }
                }
            }
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 16))

            HStack {
                Text("我的分类").font(.system(size: 13)).foregroundColor(palette.textTertiary)
                Spacer()
                Button("编辑分类") { showCategoryManager = true }.font(.system(size: 12)).foregroundColor(palette.brand)
                Button("添加分类") { showCategoryManager = true }.font(.system(size: 12)).foregroundColor(palette.brand)
            }
            VStack(spacing: 0) {
                ForEach(categoryStore.categories.filter { categorySearch.isEmpty || categoryStore.path(of: $0).localizedCaseInsensitiveContains(categorySearch) }) { c in
                    categoryRow(categoryStore.path(of: c), library.books.filter { $0.categoryID == c.id }.count) {
                        categoryFilter = .category(c.id); dismiss()
                    }
                }
            }
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 16))
        }
    }

    private func systemCategoryCount(_ key: SystemCategoryKey) -> Int {
        switch key {
        case .uncategorized: return library.books.filter { $0.categoryID == nil }.count
        case .favorite: return library.books.filter { $0.isFavorite }.count
        case .unread: return library.books.filter { $0.progress <= 0.001 }.count
        case .finished: return library.books.filter { $0.progress >= 0.995 }.count
        case .reading: return library.books.filter { $0.progress > 0.001 && $0.progress < 0.995 }.count
        case .abandoned: return library.books.filter { $0.status == .abandoned }.count
        }
    }

    private func selectSystemCategory(_ key: SystemCategoryKey) {
        switch key {
        case .uncategorized: categoryFilter = .uncategorized
        case .favorite: quickFilter = "喜欢"
        case .unread: filterProgress = "未读"
        case .finished: filterProgress = "已读"
        case .reading: filterProgress = "阅读中"
        case .abandoned: quickFilter = "弃文"
        }
        dismiss()
    }

    private func categoryRow(_ title: String, _ count: Int, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: "folder.fill").foregroundColor(palette.brand).font(.system(size: 14))
                Text(title).font(.system(size: 15)).foregroundColor(palette.textPrimary)
                Spacer()
                Text("\(count)").font(.system(size: 13)).foregroundColor(palette.textTertiary)
            }
            .padding(.vertical, 11)
            .padding(.horizontal, 14)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) { Rectangle().fill(palette.divider.opacity(0.3)).frame(height: 0.5).padding(.leading, 40) }
        }
        .buttonStyle(.plain)
    }

    // MARK: - 标签 / 作者

    private var tagTab: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("所有标签").font(.system(size: 13)).foregroundColor(palette.textTertiary)
            if library.allTags.isEmpty {
                Text("暂无标签").foregroundColor(palette.textSecondary).padding(.top, 30)
            } else {
                VStack(spacing: 0) {
                    ForEach(library.allTags, id: \.self) { t in
                        categoryRow(t, library.books.filter { $0.tags.contains(t) }.count) { tagFilter = t; dismiss() }
                    }
                }
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 16))
            }
        }
    }

    private var authorTab: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("所有作者").font(.system(size: 13)).foregroundColor(palette.textTertiary)
            if authorList.isEmpty {
                Text("暂无作者").foregroundColor(palette.textSecondary).padding(.top, 30)
            } else {
                VStack(spacing: 0) {
                    ForEach(authorList, id: \.self) { a in
                        categoryRow(a, library.books.filter { ($0.author ?? "").trimmingCharacters(in: .whitespaces) == a }.count) {
                            authorFilter = a; dismiss()
                        }
                    }
                }
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 16))
            }
        }
    }

    // MARK: - 筛选

    private var conditionTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("筛选条件").font(.system(size: 13)).foregroundColor(palette.textTertiary)
                Spacer()
                if hasAnyFilter {
                    Button("清空全部") { clearAll() }.font(.system(size: 12)).foregroundColor(palette.brand)
                }
            }
            HStack(spacing: 8) {
                ForEach(["全部满足", "任一条件"], id: \.self) { m in
                    Button { filterConditionMode = m } label: {
                        Text(m)
                            .font(.system(size: 13, weight: filterConditionMode == m ? .semibold : .regular))
                            .foregroundColor(filterConditionMode == m ? .white : palette.textSecondary)
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(filterConditionMode == m ? palette.brand : palette.surface, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            VStack(spacing: 0) {
                conditionRow("分类", categoryFilter == .all ? "设置条件" : categoryDisplayLabel) { tab = 0 }
                conditionRow("标签", tagFilter ?? "设置条件") { tab = 1 }
                conditionRow("作者", authorFilter ?? "设置条件") { tab = 2 }
                conditionRow("进度", filterProgress == "全部" ? "设置条件" : filterProgress) { openCond("进度") }
                conditionRow("大小", filterSize == "全部" ? "设置条件" : filterSize) { openCond("大小") }
                conditionRow("字数", filterWordCount == "全部" ? "设置条件" : filterWordCount) { openCond("字数") }
                conditionRow("格式", filterFormat == "全部" ? "设置条件" : filterFormat) { openCond("格式") }
                conditionRow("评分", filterRating == "全部" ? "设置条件" : filterRating) { openCond("评分") }
            }
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 16))

            Button { dismiss() } label: {
                Text("立即筛选").font(.system(size: 17, weight: .semibold)).foregroundColor(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                    .background(palette.brand, in: RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
            .padding(.top, 6)
        }
    }

    private func conditionRow(_ title: String, _ value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).font(.system(size: 15)).foregroundColor(palette.textPrimary)
                Spacer()
                Text(value).font(.system(size: 13)).foregroundColor(value == "设置条件" ? palette.brand : palette.textSecondary)
            }
            .padding(.vertical, 11)
            .padding(.horizontal, 14)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) { Rectangle().fill(palette.divider.opacity(0.3)).frame(height: 0.5).padding(.leading, 14) }
        }
        .buttonStyle(.plain)
    }

    private func openCond(_ field: String) {
        switch field {
        case "进度": condSelection = filterProgress
        case "大小": condSelection = filterSize
        case "字数": condSelection = filterWordCount
        case "格式": condSelection = filterFormat
        case "评分": condSelection = filterRating
        default: condSelection = "全部"
        }
        condItem = CondSheetItem(field: field, title: condTitle(field), options: condOptions(field))
    }

    private func condTitle(_ field: String) -> String {
        switch field {
        case "进度": return "选择阅读进度"
        case "大小": return "选择文件大小"
        case "字数": return "选择字数"
        case "格式": return "选择格式"
        case "评分": return "选择评分"
        default: return "选择"
        }
    }

    private func condOptions(_ field: String) -> [String] {
        switch field {
        case "进度": return ["未读", "阅读中", "已读", "全部"]
        case "大小": return ["小于1MB", "1-5MB", "大于5MB", "全部"]
        case "字数": return ["小于10万", "10-50万", "大于50万", "全部"]
        case "格式": return ["TXT", "EPUB", "DOCX", "HTML", "全部"]
        case "评分": return ["5星", "4星及以上", "3星及以上", "2星及以上", "全部"]
        default: return ["全部"]
        }
    }

    private func applyCond(_ field: String) {
        switch field {
        case "进度": filterProgress = condSelection
        case "大小": filterSize = condSelection
        case "字数": filterWordCount = condSelection
        case "格式": filterFormat = condSelection
        case "评分": filterRating = condSelection
        default: break
        }
        condItem = nil
    }
}

struct CondSheetItem: Identifiable {
    let id = UUID()
    let field: String
    let title: String
    let options: [String]
}

struct ConditionPickerSheet: View {
    let title: String
    let options: [String]
    @Binding var selection: String
    var onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appPalette) private var palette

    var body: some View {
        VStack(spacing: 14) {
            Text(title).font(.system(size: 18, weight: .semibold)).foregroundColor(palette.textPrimary).padding(.top, 18)
            HStack(spacing: 5) {
                ForEach(options, id: \.self) { o in
                    Button { selection = o } label: {
                        Text(o)
                            .font(.system(size: 12, weight: selection == o ? .semibold : .regular))
                            .foregroundColor(selection == o ? .white : palette.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(selection == o ? palette.brand : palette.surface, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer(minLength: 0)
            HStack(spacing: 10) {
                Button { dismiss() } label: {
                    Text("取消").font(.system(size: 16)).foregroundColor(palette.textSecondary)
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
                }.buttonStyle(.plain)
                Button { onConfirm(); dismiss() } label: {
                    Text("确定").font(.system(size: 16, weight: .semibold)).foregroundColor(.white)
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                        .background(palette.brand, in: RoundedRectangle(cornerRadius: 12))
                }.buttonStyle(.plain)
            }
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 16)
        .background(palette.background.ignoresSafeArea())
    }
}