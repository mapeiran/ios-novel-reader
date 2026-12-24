import SwiftUI

/// Readingo「高级设置」分组入口
struct AdvancedSettingsView: View {
    @Environment(\.appPalette) private var palette
    @EnvironmentObject var settings: ReaderSettings

    var body: some View {
        List {
            Section("外观") {
                NavigationLink { ShelfSettingsView() } label: { Label("书架设置", systemImage: "books.vertical") }
                NavigationLink { ThemeSettingsView() } label: { Label("主题设置", systemImage: "paintpalette") }
                NavigationLink { TagListView() } label: { Label("标签设置", systemImage: "tag") }
                NavigationLink { TabBarSettingsView() } label: { Label("底栏功能配置", systemImage: "rectangle.bottomthird.inset.filled") }
                NavigationLink { AppThemeSettingsView() } label: { Label("应用图标", systemImage: "app.badge") }
            }
            Section("阅读") {
                NavigationLink { FunctionSettingsView() } label: { Label("功能设置", systemImage: "switch.2") }
                NavigationLink { InterfaceSettingsView() } label: { Label("界面设置", systemImage: "rectangle.on.rectangle") }
                NavigationLink { HighlightSettingsView() } label: { Label("划线设置", systemImage: "pencil.tip") }
                NavigationLink { LayoutSettingsView() } label: { Label("排版设置", systemImage: "text.alignleft") }
            }
            Section("交互") {
                NavigationLink { InteractionSettingsView() } label: { Label("交互设置", systemImage: "hand.tap") }
            }
            Section("功能设置") {
                NavigationLink { ImportSettingsView() } label: { Label("导入设置", systemImage: "square.and.arrow.down") }
                NavigationLink { ZipSettingsView() } label: { Label("解压设置", systemImage: "archivebox") }
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("高级设置")
    }
}

/// 排版设置
struct LayoutSettingsView: View {
    @EnvironmentObject var settings: ReaderSettings

    var body: some View {
        Form {
            Section("排版") {
                Toggle("首行缩进", isOn: $settings.firstLineIndent)
                Picker("对齐方式", selection: $settings.textAlignment) {
                    ForEach(ReaderTextAlignment.allCases) { Text($0.rawValue).tag($0) }
                }
                Toggle("分页底部对齐", isOn: $settings.bottomAlignedPagination)
                Picker("翻页方向", selection: $settings.readingDirection) {
                    ForEach(ReadingDirection.allCases) { Text($0.rawValue).tag($0) }
                }
                NavigationLink("间距设置") { ReaderSpacingView() }
                Picker("目录生成策略", selection: $settings.chapterGenerateStrategy) {
                    Text("自动").tag("自动"); Text("手动").tag("手动")
                }
            }
        }
        .navigationTitle("排版设置")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 界面设置
struct InterfaceSettingsView: View {
    @EnvironmentObject var settings: ReaderSettings

    var body: some View {
        Form {
            Section("界面") {
                Toggle("阅读界面显示状态栏", isOn: $settings.showStatusBar)
                Toggle("显示滚动条", isOn: $settings.showScrollBar)
                Toggle("分页底部对齐", isOn: $settings.bottomAlignedPagination)
                Picker("翻页模式", selection: $settings.pageTurnStyle) {
                    ForEach(PageTurnStyle.allCases) { Text($0.rawValue).tag($0) }
                }
                Picker("无操作自动熄屏", selection: $settings.autoScreenOffMinutes) {
                    Text("关闭").tag(0.0)
                    ForEach([1.0, 3.0, 5.0, 10.0, 15.0, 30.0], id: \.self) { m in
                        Text("\(Int(m)) 分钟").tag(m)
                    }
                }
                Toggle("章节列表全高", isOn: $settings.chapterListFullHeight)
                Toggle("滑动条显示按钮", isOn: $settings.sliderShowButtons)
                Toggle("滚动翻页显示状态栏", isOn: $settings.scrollShowStatusBar)
                Picker("书签显示次序", selection: $settings.bookmarkSortOrder) {
                    Text("添加时间").tag("添加时间"); Text("阅读进度").tag("阅读进度")
                }
                Picker("笔记显示次序", selection: $settings.noteSortOrder) {
                    Text("添加时间").tag("添加时间"); Text("阅读进度").tag("阅读进度")
                }
                Picker("章节列表后方数字", selection: $settings.chapterListTrailing) {
                    Text("无").tag("无")
                    Text("章节序号").tag("章节序号")
                    Text("字数").tag("字数")
                }
            }
            Section("阅读界面") {
                NavigationLink("阅读界面更多菜单设置") { ReaderMenuConfigView(title: "阅读界面更多菜单设置") }
                NavigationLink("阅读界面划线菜单设置") { ReaderMenuConfigView(title: "阅读界面划线菜单设置") }
                NavigationLink("阅读界面设为菜单设置") { ReaderMenuConfigView(title: "阅读界面设为菜单设置") }
                Picker("章节标题高度", selection: $settings.chapterTitleHeight) {
                    Text("标准").tag("标准"); Text("全高").tag("全高")
                }
                Picker("章节标题区数字", selection: $settings.chapterTitleAreaNumber) {
                    Text("无").tag("无"); Text("页码").tag("页码"); Text("字数").tag("字数")
                }
                Toggle("阅读菜单显示状态栏", isOn: $settings.readerMenuShowStatusBar)
                NavigationLink("阅读界面状态栏设置") { ReaderStatusBarSettingView() }
            }
        }
        .navigationTitle("界面设置")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 交互设置
struct InteractionSettingsView: View {
    @EnvironmentObject var settings: ReaderSettings

    var body: some View {
        Form {
            Section("交互") {
                Toggle("点击翻页", isOn: $settings.tapToTurn)
                Toggle("音量键翻页", isOn: $settings.volumeKeyTurn)
                Toggle("iPad 横屏双页", isOn: $settings.dualPageLandscape)
                Picker("翻页模式", selection: $settings.pageTurnStyle) {
                    ForEach(PageTurnStyle.allCases) { Text($0.rawValue).tag($0) }
                }
                Picker("翻页方向", selection: $settings.readingDirection) {
                    ForEach(ReadingDirection.allCases) { Text($0.rawValue).tag($0) }
                }
                HStack {
                    Text("点击区域")
                    Slider(value: $settings.tapZoneRatio, in: 0.2...0.45, step: 0.01)
                    Text("\(Int(settings.tapZoneRatio * 100))%").frame(width: 40, alignment: .trailing)
                }
            }
        }
        .navigationTitle("交互设置")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 功能设置
struct FunctionSettingsView: View {
    @EnvironmentObject var settings: ReaderSettings

    var body: some View {
        Form {
            Section("功能") {
                Toggle("繁体转简体", isOn: $settings.simplifiedChinese)
                Toggle("阅读时常亮", isOn: $settings.keepScreenOn)
                Stepper("自动阅读间隔：\(Int(settings.autoReadInterval)) 秒", value: $settings.autoReadInterval, in: 5...120, step: 5)
                Picker("无操作自动熄屏", selection: $settings.autoScreenOffMinutes) {
                    Text("关闭").tag(0.0)
                    ForEach([1.0, 3.0, 5.0, 10.0, 15.0, 30.0], id: \.self) { m in
                        Text("\(Int(m)) 分钟").tag(m)
                    }
                }
                Picker("点击翻页动画", selection: $settings.tapTurnAnimation) {
                    Text("无动画").tag("无动画"); Text("淡入").tag("淡入"); Text("滑动").tag("滑动")
                }
                Toggle("阅读至100%标记为已读", isOn: $settings.markReadAt100)
                Picker("上音量键", selection: $settings.volumeUpAction) {
                    Text("上一页").tag("上一页"); Text("下一页").tag("下一页")
                }
                Picker("下音量键", selection: $settings.volumeDownAction) {
                    Text("上一页").tag("上一页"); Text("下一页").tag("下一页")
                }
            }
        }
        .navigationTitle("功能设置")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 导入设置
struct ImportSettingsView: View {
    @EnvironmentObject var settings: ReaderSettings

    var body: some View {
        Form {
            Section("导入") {
                Toggle("导入文件时显示分类", isOn: $settings.importShowCategory)
                Toggle("导入后立即打开文件", isOn: $settings.importOpenAfter)
                Toggle("禁止导入同名文件", isOn: $settings.importNoDuplicate)
            }
        }
        .navigationTitle("导入设置")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 划线设置
struct HighlightSettingsView: View {
    @EnvironmentObject var settings: ReaderSettings

    var body: some View {
        Form {
            Section("划线") {
                Toggle("显示划线", isOn: $settings.showHighlights)
                Toggle("划线显示下划线", isOn: $settings.highlightUnderline)
                Toggle("划线显示背景色", isOn: $settings.highlightBackground)
                Toggle("笔记下划线", isOn: $settings.noteUnderline)
            }
            Section("划线菜单") {
                Picker("划线菜单设置", selection: $settings.highlightMenuMode) {
                    Text("简易").tag("简易"); Text("进阶").tag("进阶")
                }
                NavigationLink("划线菜单默认颜色配置") { HighlightColorConfigView() }
            }
            Section("划线样式") {
                Picker("正文划线样式", selection: $settings.highlightLineStyle) {
                    Text("实线").tag("实线"); Text("虚线").tag("虚线"); Text("波浪线").tag("波浪线")
                }
                Picker("正文下划线样式", selection: $settings.highlightUnderlineStyle) {
                    Text("实线").tag("实线"); Text("虚线").tag("虚线")
                }
                Toggle("章节标题划线", isOn: $settings.highlightChapterTitle)
                Slider(value: $settings.highlightThickness, in: 0.5...4, step: 0.5) { Text("划线粗细") }
                Text("划线粗细：\(String(format: "%.1f", settings.highlightThickness)) pt").font(.caption)
                Slider(value: $settings.highlightTextDistance, in: 0...10, step: 1) { Text("划线与文字距离") }
                Text("划线与文字距离：\(Int(settings.highlightTextDistance)) pt").font(.caption)
                Slider(value: $settings.highlightOpacity, in: 0.1...1.0, step: 0.1) { Text("划线透明度") }
                Text("划线透明度：\(Int(settings.highlightOpacity * 100))%").font(.caption)
                Toggle("下划线跟随文字", isOn: $settings.highlightUnderlineFollowText)
                Toggle("在划线尾部显示标识", isOn: $settings.highlightTailMark)
                Picker("笔记划线样式", selection: $settings.noteHighlightStyle) {
                    Text("实线").tag("实线"); Text("虚线").tag("虚线")
                }
                Toggle("笔记列表显示下划线", isOn: $settings.noteListUnderline)
            }
            Section {
                Text("长按正文选中句子后，可选 黄 / 绿 / 蓝 / 粉 四色划线，或写笔记。")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .navigationTitle("划线设置")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 解压设置（只读信息页）
struct ZipSettingsView: View {
    var body: some View {
        Form {
            Section("Zip 解压引擎") {
                HStack {
                    Text("Zip 解压引擎")
                    Spacer()
                    Text("引擎1（标准）").foregroundColor(.secondary)
                }
            }
            Section {
                Text("支持 .zip 导入；加密压缩包（ZipCrypto）会提示输入密码。")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .navigationTitle("解压设置")
        .navigationBarTitleDisplayMode(.inline)
    }
}