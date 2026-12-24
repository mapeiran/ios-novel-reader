import SwiftUI

/// Readingo「高级设置」分组入口
struct AdvancedSettingsView: View {
    @Environment(\.appPalette) private var palette
    @EnvironmentObject var settings: ReaderSettings

    var body: some View {
        List {
            Section("外观") {
                NavigationLink { AppThemeSettingsView() } label: { Label("书架设置", systemImage: "books.vertical") }
                NavigationLink { AppThemeSettingsView() } label: { Label("主题设置", systemImage: "paintpalette") }
                NavigationLink { TagListView() } label: { Label("标签设置", systemImage: "tag") }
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