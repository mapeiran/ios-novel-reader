import SwiftUI
import PhotosUI

/// 阅读设置 Form 内容（Settings tab 与阅读器内 sheet 共用）
struct ReaderSettingsContent: View {
    var bookID: UUID? = nil
    @EnvironmentObject var settings: ReaderSettings
    @Environment(\.appPalette) private var palette
    @State private var bgItem: PhotosPickerItem?
    @ObservedObject private var bgStore = ReaderBackgroundStore.shared

    var body: some View {
        Form {
            if let bookID {
                Section("单本设置") {
                    NavigationLink("单本设置（主题 / 排版 / 仿生阅读）") {
                        BookSettingsView(bookID: bookID)
                    }
                }
            }

            Section("排版") {
                Picker("首行缩进", selection: $settings.firstLineIndent) {
                    Text("无").tag(false)
                    Text("两字").tag(true)
                }
                Picker("对齐方式", selection: $settings.textAlignment) {
                    ForEach(ReaderTextAlignment.allCases) { Text($0.rawValue).tag($0) }
                }
                NavigationLink("间距设置") { ReaderSpacingView() }
                Toggle("下划线", isOn: $settings.highlightUnderline)
            }

            Section("外观") {
                Toggle("阅读界面显示状态栏", isOn: $settings.showStatusBar)
                Toggle("阅读界面显示章节标题", isOn: $settings.showChapterTitle)
                Toggle("阅读菜单显示进度条", isOn: $settings.showReaderProgress)
                Toggle("阅读菜单显示剩余时长", isOn: $settings.showReaderRemaining)
                Toggle("阅读菜单显示书名", isOn: $settings.showReaderBookTitle)
                Toggle("底部横条自动隐藏", isOn: $settings.readerBottomBarAutoHide)
                Toggle("章节标题独立样式", isOn: $settings.chapterTitleSeparateStyle)
                if settings.chapterTitleSeparateStyle {
                    Stepper("章节标题字号：\(Int(settings.chapterTitleSize))", value: $settings.chapterTitleSize, in: 16...48, step: 1)
                    Stepper("章节标题下间距：\(Int(settings.chapterTitleSpacing))", value: $settings.chapterTitleSpacing, in: 0...80, step: 1)
                    Picker("章节标题对齐", selection: $settings.chapterTitleAlignment) {
                        Text("居中").tag("居中")
                        Text("左对齐").tag("左对齐")
                        Text("右对齐").tag("右对齐")
                    }
                }
                NavigationLink("页眉页脚") { ReaderHeaderFooterSettingsView() }
                Picker("阅读界面左上角", selection: $settings.readerTopLeft) {
                    Text("章节名").tag("章节名"); Text("书名").tag("书名"); Text("无").tag("无")
                }
                Picker("阅读界面左下角", selection: $settings.readerBottomLeft) {
                    Text("时间").tag("时间"); Text("无").tag("无")
                }
                Picker("阅读界面右下角", selection: $settings.readerBottomRight) {
                    Text("页码").tag("页码"); Text("全文页码").tag("全文页码"); Text("百分比").tag("百分比"); Text("无").tag("无")
                }
                Toggle("显示滚动条", isOn: $settings.showScrollBar)
                Toggle("分页底部对齐", isOn: $settings.bottomAlignedPagination)
                Toggle("深色模式自动切换夜间主题", isOn: $settings.autoNightTheme)
                if settings.autoNightTheme {
                    Picker("夜间主题", selection: $settings.nightThemeKey) {
                        ForEach(ReaderThemeStore.shared.all) { theme in
                            Text(theme.title).tag(theme.key)
                        }
                    }
                }
                NavigationLink("主题管理（导入 / 导出）") { ThemeManagerView() }
                PhotosPicker(selection: $bgItem, matching: .images) { Text("选择阅读背景图") }
                if bgStore.imageData != nil {
                    Button("移除阅读背景图", role: .destructive) { bgStore.clear() }
                }
            }

            Section("交互") {
                Picker("翻页模式", selection: $settings.pageTurnStyle) {
                    ForEach(PageTurnStyle.allCases) { Text($0.rawValue).tag($0) }
                }
                Toggle("点击翻页", isOn: $settings.tapToTurn)
                HStack {
                    Text("点击区域")
                    Slider(value: $settings.tapZoneRatio, in: 0.2...0.45, step: 0.01)
                    Text("\(Int(settings.tapZoneRatio * 100))%").frame(width: 40, alignment: .trailing)
                }
                Toggle("音量键翻页", isOn: $settings.volumeKeyTurn)
                Toggle("iPad 横屏双页", isOn: $settings.dualPageLandscape)
                Picker("翻页方向", selection: $settings.readingDirection) {
                    ForEach(ReadingDirection.allCases) { Text($0.rawValue).tag($0) }
                }
                Picker("无操作自动熄屏", selection: $settings.autoScreenOffMinutes) {
                    Text("关闭").tag(0.0)
                    ForEach([1.0, 3.0, 5.0, 10.0, 15.0, 30.0], id: \.self) { m in
                        Text("\(Int(m)) 分钟").tag(m)
                    }
                }
            }

            Section("阅读主题") {
                ThemePickerGrid(selection: $settings.themeKey)
            }

            Section("字体") {
                NavigationLink("字体管理") { FontSettingsView() }
            }

            Section("听书") {
                Picker("朗读服务", selection: $settings.ttsProvider) {
                    Text("系统语音").tag("系统语音")
                    Text("Azure 语音").tag("Azure 语音")
                    Text("OpenAI 语音").tag("OpenAI 语音")
                }
                if settings.ttsProvider == "Azure 语音" {
                    SecureField("Azure 订阅密钥", text: $settings.azureSpeechKey)
                    TextField("区域（如 eastasia）", text: $settings.azureSpeechRegion)
                    TextField("语音（如 zh-CN-XiaoxiaoNeural）", text: $settings.azureSpeechVoice)
                }
                if settings.ttsProvider == "OpenAI 语音" {
                    SecureField("OpenAI API Key", text: $settings.openAISpeechKey)
                    TextField("模型（tts-1）", text: $settings.openAISpeechModel)
                    Picker("音色", selection: $settings.openAISpeechVoice) {
                        ForEach(["alloy", "echo", "fable", "onyx", "nova", "shimmer"], id: \.self) { v in
                            Text(v).tag(v)
                        }
                    }
                    TextField("API 地址", text: $settings.openAISpeechBaseURL)
                }
                if settings.ttsProvider == "系统语音" {
                Picker("语音", selection: $settings.speechVoiceID) {
                    Text("默认中文语音").tag("")
                    ForEach(SpeechService.chineseVoices, id: \.identifier) { v in
                        Text("\(v.name) (\(v.language))").tag(v.identifier)
                    }
                }
                HStack {
                    Text("语速")
                    Slider(value: $settings.speechRate, in: 0.3...0.8, step: 0.05)
                    Text(String(format: "%.2f", settings.speechRate)).frame(width: 40, alignment: .trailing)
                }
                Toggle("读完自动续播下一页", isOn: $settings.speechAutoContinue)
                Picker("播放模式", selection: $settings.speechPlaybackMode) {
                    ForEach(SpeechPlaybackMode.allCases) { Text($0.rawValue).tag($0) }
                }
                Picker("定时停止", selection: $settings.speechTimerMinutes) {
                    Text("关闭").tag(0.0)
                    ForEach([5.0, 10.0, 15.0, 30.0, 60.0], id: \.self) { m in
                        Text("\(Int(m)) 分钟").tag(m)
                    }
                }
                }
            }

            Section("其他") {
                Toggle("繁体转简体", isOn: $settings.simplifiedChinese)
                Toggle("阅读时常亮", isOn: $settings.keepScreenOn)
                Stepper("自动阅读间隔：\(Int(settings.autoReadInterval)) 秒", value: $settings.autoReadInterval, in: 5...120, step: 5)
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .onChange(of: bgItem) { item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    bgStore.setImage(data)
                }
            }
        }
    }
}

/// Readingo 风格「间距设置」子页
struct ReaderSpacingView: View {
    @EnvironmentObject var settings: ReaderSettings

    var body: some View {
        Form {
            HStack {
                Text("字号")
                Slider(value: $settings.fontSize, in: 12...36, step: 1)
                Text("\(Int(settings.fontSize))").frame(width: 30, alignment: .trailing)
            }
            HStack {
                Text("行间距")
                Slider(value: $settings.lineSpacing, in: 0...20, step: 1)
                Text("\(Int(settings.lineSpacing))").frame(width: 30, alignment: .trailing)
            }
            HStack {
                Text("段间距")
                Slider(value: $settings.paragraphSpacing, in: 0...30, step: 1)
                Text("\(Int(settings.paragraphSpacing))").frame(width: 30, alignment: .trailing)
            }
            HStack {
                Text("字间距")
                Slider(value: $settings.letterSpacing, in: 0...5, step: 0.5)
                Text("\(settings.letterSpacing, specifier: "%.1f")").frame(width: 30, alignment: .trailing)
            }
            HStack {
                Text("页边距")
                Slider(value: $settings.margin, in: 0...40, step: 1)
                Text("\(Int(settings.margin))").frame(width: 30, alignment: .trailing)
            }
        }
        .navigationTitle("间距设置")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 主题选择网格（Readingo reader_themes.json）
struct ThemePickerGrid: View {
    @Binding var selection: String
    @ObservedObject private var store = ReaderThemeStore.shared

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 60), spacing: 10)], spacing: 10) {
            ForEach(store.all) { theme in
                Button { selection = theme.key } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color(UIColor(themeColorString: theme.backgroundColor)))
                        Text("Aa")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundColor(Color(theme.textUIColor))
                    }
                    .frame(height: 46)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(selection == theme.key ? Color.accentColor : Color.secondary.opacity(0.25),
                                    lineWidth: selection == theme.key ? 2.5 : 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// 阅读器里弹出用的 sheet 包装
struct ReaderSettingsSheet: View {
    var bookID: UUID? = nil
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ReaderSettingsContent(bookID: bookID)
                .navigationTitle("阅读设置")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("完成") { dismiss() }
                    }
                }
        }
    }
}

/// 页眉页脚设置（自定义文字）
struct ReaderHeaderFooterSettingsView: View {
    @EnvironmentObject var settings: ReaderSettings

    var body: some View {
        Form {
            Section("页眉") {
                TextField("页眉文字（留空不显示）", text: $settings.headerText)
            }
            Section("页脚") {
                TextField("页脚文字（留空不显示）", text: $settings.footerText)
            }
            Section {
                Text("页眉显示在页面顶部居中，页脚显示在页面底部居中；控制栏隐藏时可见。")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .navigationTitle("页眉页脚")
        .navigationBarTitleDisplayMode(.inline)
    }
}