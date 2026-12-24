import SwiftUI

/// 单本设置：单独主题、排版覆盖、仿生阅读
struct BookSettingsView: View {
    let bookID: UUID

    @EnvironmentObject var settings: ReaderSettings
    @Environment(\.appPalette) private var palette
    @ObservedObject private var store = BookSettingsStore.shared
    @ObservedObject private var themeStore = ReaderThemeStore.shared

    private var bs: BookSettings { store.settings(for: bookID) }

    var body: some View {
        Form {
            Section("阅读主题（单本）") {
                Picker("日间主题", selection: Binding(
                    get: { bs.themeKey ?? "" },
                    set: { v in store.update(bookID) { $0.themeKey = v.isEmpty ? nil : v } })) {
                    Text("跟随全局").tag("")
                    ForEach(themeStore.all) { t in Text(t.title).tag(t.key) }
                }
                Picker("夜间主题", selection: Binding(
                    get: { bs.nightThemeKey ?? "" },
                    set: { v in store.update(bookID) { $0.nightThemeKey = v.isEmpty ? nil : v } })) {
                    Text("跟随全局").tag("")
                    ForEach(themeStore.all) { t in Text(t.title).tag(t.key) }
                }
            }

            Section("排版") {
                Toggle("使用单本排版设置", isOn: Binding(
                    get: { bs.overrideTypography ?? false },
                    set: { v in store.update(bookID) { $0.overrideTypography = v } }))

                if bs.overrideTypography == true {
                    HStack {
                        Text("字号")
                        Slider(value: Binding(
                            get: { bs.fontSize ?? settings.fontSize },
                            set: { v in store.update(bookID) { $0.fontSize = v } }),
                               in: 12...36, step: 1)
                        Text("\(Int(bs.fontSize ?? settings.fontSize))").frame(width: 30, alignment: .trailing)
                    }
                    HStack {
                        Text("行间距")
                        Slider(value: Binding(
                            get: { bs.lineSpacing ?? settings.lineSpacing },
                            set: { v in store.update(bookID) { $0.lineSpacing = v } }),
                               in: 0...20, step: 1)
                        Text("\(Int(bs.lineSpacing ?? settings.lineSpacing))").frame(width: 30, alignment: .trailing)
                    }
                    HStack {
                        Text("段间距")
                        Slider(value: Binding(
                            get: { bs.paragraphSpacing ?? settings.paragraphSpacing },
                            set: { v in store.update(bookID) { $0.paragraphSpacing = v } }),
                               in: 0...30, step: 1)
                        Text("\(Int(bs.paragraphSpacing ?? settings.paragraphSpacing))").frame(width: 30, alignment: .trailing)
                    }
                    Picker("首行缩进", selection: Binding(
                        get: { bs.firstLineIndent ?? settings.firstLineIndent },
                        set: { v in store.update(bookID) { $0.firstLineIndent = v } })) {
                        Text("无").tag(false)
                        Text("两字").tag(true)
                    }
                }
            }

            Section("仿生阅读") {
                Toggle("开启仿生阅读", isOn: Binding(
                    get: { bs.bionicReading ?? false },
                    set: { v in store.update(bookID) { $0.bionicReading = v } }))
                Text("把每段文字的前半加粗，帮助视线聚焦。")
                    .font(.caption).foregroundColor(.secondary)
            }

            Section {
                Button("恢复跟随全局", role: .destructive) { store.reset(bookID) }
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("单本设置")
        .navigationBarTitleDisplayMode(.inline)
    }
}