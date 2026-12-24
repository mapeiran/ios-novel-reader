import SwiftUI

/// 书架设置（Readingo 38）
struct ShelfSettingsView: View {
    @EnvironmentObject var settings: ReaderSettings

    var body: some View {
        Form {
            Section("书架") {
                Picker("网格视图列数", selection: $settings.shelfGridColumns) {
                    ForEach(2...6, id: \.self) { n in Text("\(n) 列").tag(n) }
                }
                Text("仅在 iPhone 下生效").font(.caption).foregroundColor(.secondary)
                Picker("书架点击动作", selection: $settings.shelfClickAction) {
                    Text("阅读").tag("阅读"); Text("选择").tag("选择"); Text("书籍详情").tag("书籍详情")
                }
                Picker("书架长按菜单设置", selection: $settings.shelfLongPressMenu) {
                    Text("默认").tag("默认"); Text("精简").tag("精简"); Text("关闭").tag("关闭")
                }
                Picker("书架右上角菜单设置", selection: $settings.shelfTopRightMenu) {
                    Text("默认").tag("默认"); Text("精简").tag("精简"); Text("关闭").tag("关闭")
                }
                NavigationLink("系统分类设置") { CategoryManagementView() }
                Toggle("封面显示圆角", isOn: $settings.shelfCoverCorner)
                Toggle("封面显示阴影", isOn: $settings.shelfCoverShadow)
                Toggle("打开书籍时显示封面动画", isOn: $settings.shelfOpenCoverAnimation)
                Toggle("优先使用封面集封面", isOn: $settings.shelfPreferCoverSet)
                Picker("封面点击事件", selection: $settings.shelfCoverTapAction) {
                    Text("阅读").tag("阅读"); Text("选择").tag("选择"); Text("书籍详情").tag("书籍详情")
                }
                Picker("封面填充样式", selection: $settings.shelfCoverFillMode) {
                    Text("保持比例").tag("保持比例"); Text("填满").tag("填满")
                }
                Toggle("分类封面背景透明", isOn: $settings.shelfCategoryCoverTransparent)
                Toggle("书架显示喜欢", isOn: $settings.shelfShowLikes)
                Text("目前仅大列表和详情列表支持显示喜欢").font(.caption).foregroundColor(.secondary)
            }
        }
        .navigationTitle("书架设置")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 主题设置（Readingo 39）
struct ThemeSettingsView: View {
    @EnvironmentObject var settings: ReaderSettings
    @ObservedObject private var categoryStore = CategoryStore.shared

    var body: some View {
        Form {
            Section("主题") {
                Toggle("导入主题后立即应用", isOn: $settings.themeApplyOnImport)
                Text("开启后，导入或打开主题文件时会自动应用该主题。关闭后，主题只会导入到主题列表，不会立即应用。")
                    .font(.caption).foregroundColor(.secondary)
                Toggle("优先使用应用主题关联的阅读主题", isOn: $settings.themeUseAssociatedReaderTheme)
                Picker("主题默认关联资源-日间", selection: $settings.themeDayReaderTheme) {
                    Text("未设置").tag("")
                    ForEach(ReaderThemeStore.shared.all) { t in Text(t.title).tag(t.key) }
                }
                Picker("主题默认关联资源-夜间", selection: $settings.themeNightReaderTheme) {
                    Text("未设置").tag("")
                    ForEach(ReaderThemeStore.shared.all) { t in Text(t.title).tag(t.key) }
                }
                Text("配置主题关联资源默认配置。切换新主题时，若该主题未设置对应的日间或夜间关联资源，则使用此处设置的默认配置；若未配置则不进行关联。")
                    .font(.caption).foregroundColor(.secondary)
                Toggle("启动时随机切换主题", isOn: $settings.themeRandomOnLaunch)
                Picker("随机主题范围", selection: $settings.themeRandomScope) {
                    Text("全部分类").tag("全部分类")
                    ForEach(AppTheme.all) { t in Text(t.title).tag(t.title) }
                }
                Text("勾选分类将参与书架菜单与启动时的随机主题切换，未勾选分类将被排除。")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .navigationTitle("主题设置")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 底栏图标 / 底栏功能配置（Readingo 40 / 41）
struct TabBarSettingsView: View {
    @EnvironmentObject var settings: ReaderSettings

    private func hiddenBinding(_ t: AppRootTab) -> Binding<Bool> {
        Binding(
            get: { settings.tabHiddenItems.split(separator: ",").map(String.init).contains(t.rawValue) },
            set: { hidden in
                var arr = settings.tabHiddenItems.split(separator: ",").map(String.init)
                if hidden {
                    if !arr.contains(t.rawValue) { arr.append(t.rawValue) }
                } else {
                    arr.removeAll { $0 == t.rawValue }
                }
                settings.tabHiddenItems = arr.joined(separator: ",")
            }
        )
    }

    var body: some View {
        Form {
            Section("底栏") {
                Picker("底栏样式", selection: $settings.tabBackgroundStyle) {
                    Text("原生样式").tag("原生样式"); Text("主题配色").tag("主题配色")
                }
                Picker("底栏图标大小", selection: $settings.tabIconSize) {
                    Text("标准").tag("标准"); Text("大").tag("大"); Text("小").tag("小")
                }
                Toggle("底栏显示文字", isOn: $settings.tabShowText)
                Text("该选项仅在 iOS 26 以下版本生效。设置为主题配色时，这里 tab 背景颜色才会使用当前主题颜色。")
                    .font(.caption).foregroundColor(.secondary)
            }
            Section("底栏功能配置") {
                ForEach(AppRootTab.allCases) { t in
                    Toggle(t.rawValue, isOn: hiddenBinding(t))
                }
                Text("关闭功能将收纳到书架右上角菜单最下方展示。可拖动右侧滑块调整底栏功能次序。")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .navigationTitle("底栏功能配置")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 划线菜单默认颜色配置
struct HighlightColorConfigView: View {
    @AppStorage("highlightDefaultColor") private var selected = "黄"
    private let colors: [(String, Color)] = [("黄", .yellow), ("绿", .green), ("蓝", .blue), ("粉", .pink)]

    var body: some View {
        List(colors, id: \.0) { name, color in
            Button { selected = name } label: {
                HStack {
                    Circle().fill(color.opacity(0.7)).frame(width: 22, height: 22)
                    Text(name)
                    Spacer()
                    if selected == name { Image(systemName: "checkmark").foregroundColor(.accentColor) }
                }
            }
            .foregroundColor(.primary)
        }
        .navigationTitle("划线菜单默认颜色配置")
    }
}

/// 阅读界面菜单设置（更多菜单 / 划线菜单 / 设为菜单）
struct ReaderMenuConfigView: View {
    @EnvironmentObject var settings: ReaderSettings
    let title: String

    var body: some View {
        Form {
            Section(title) {
                Toggle("阅读菜单显示进度条", isOn: $settings.showReaderProgress)
                Toggle("阅读菜单显示剩余时长", isOn: $settings.showReaderRemaining)
                Toggle("阅读菜单显示书名", isOn: $settings.showReaderBookTitle)
                Toggle("阅读菜单显示状态栏", isOn: $settings.readerMenuShowStatusBar)
                Toggle("底部横条自动隐藏", isOn: $settings.readerBottomBarAutoHide)
                Toggle("滑动条显示按钮", isOn: $settings.sliderShowButtons)
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 阅读界面状态栏设置
struct ReaderStatusBarSettingView: View {
    @EnvironmentObject var settings: ReaderSettings

    var body: some View {
        Form {
            Section("状态栏") {
                Toggle("阅读界面显示状态栏", isOn: $settings.showStatusBar)
                Toggle("滚动翻页显示状态栏", isOn: $settings.scrollShowStatusBar)
                Toggle("阅读菜单显示状态栏", isOn: $settings.readerMenuShowStatusBar)
            }
        }
        .navigationTitle("阅读界面状态栏设置")
        .navigationBarTitleDisplayMode(.inline)
    }
}


/// 阅读界面更多菜单设置
struct ReaderMoreMenuConfigView: View {
    @EnvironmentObject var settings: ReaderSettings

    var body: some View {
        Form {
            Section("阅读界面更多菜单设置") {
                Toggle("阅读菜单显示进度条", isOn: $settings.showReaderProgress)
                Toggle("阅读菜单显示剩余时长", isOn: $settings.showReaderRemaining)
                Toggle("阅读菜单显示书名", isOn: $settings.showReaderBookTitle)
                Toggle("阅读菜单显示状态栏", isOn: $settings.readerMenuShowStatusBar)
                Toggle("底部横条自动隐藏", isOn: $settings.readerBottomBarAutoHide)
                Toggle("滑动条显示按钮", isOn: $settings.sliderShowButtons)
            }
        }
        .navigationTitle("阅读界面更多菜单设置")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 阅读界面划线菜单设置
struct ReaderHighlightMenuConfigView: View {
    @EnvironmentObject var settings: ReaderSettings

    var body: some View {
        Form {
            Section("阅读界面划线菜单设置") {
                Picker("划线菜单设置", selection: $settings.highlightMenuMode) {
                    Text("简易").tag("简易"); Text("进阶").tag("进阶")
                }
                Toggle("显示划线", isOn: $settings.showHighlights)
                Toggle("划线显示下划线", isOn: $settings.highlightUnderline)
                Toggle("划线显示背景色", isOn: $settings.highlightBackground)
                Toggle("在划线尾部显示标识", isOn: $settings.highlightTailMark)
                Toggle("笔记下划线", isOn: $settings.noteUnderline)
            }
        }
        .navigationTitle("阅读界面划线菜单设置")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 阅读界面设为菜单设置
struct ReaderSetAsMenuConfigView: View {
    @EnvironmentObject var settings: ReaderSettings

    var body: some View {
        Form {
            Section("阅读界面设为菜单设置") {
                Picker("阅读菜单样式", selection: $settings.readerMenuStyle) {
                    Text("现代样式").tag("现代样式"); Text("传统样式").tag("传统样式")
                }
                Picker("顶栏下拉菜单样式", selection: $settings.topBarDropdownStyle) {
                    Text("现代样式").tag("现代样式"); Text("传统样式").tag("传统样式")
                }
                Toggle("阅读界面显示章节标题", isOn: $settings.showChapterTitle)
                Picker("章节标题对齐", selection: $settings.chapterTitleAlignment) {
                    Text("居中").tag("居中"); Text("左对齐").tag("左对齐"); Text("右对齐").tag("右对齐")
                }
            }
        }
        .navigationTitle("阅读界面设为菜单设置")
        .navigationBarTitleDisplayMode(.inline)
    }
}
