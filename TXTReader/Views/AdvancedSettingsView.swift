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
                NavigationLink { ReaderSettingsContent() } label: { Label("功能设置", systemImage: "switch.2") }
                NavigationLink { ReaderSettingsContent() } label: { Label("界面设置", systemImage: "rectangle.on.rectangle") }
                NavigationLink { ReaderSettingsContent() } label: { Label("划线设置", systemImage: "pencil.tip") }
                NavigationLink { ReaderSpacingView() } label: { Label("排版设置", systemImage: "text.alignleft") }
            }
            Section("交互") {
                NavigationLink { ReaderSettingsContent() } label: { Label("交互设置", systemImage: "hand.tap") }
            }
            Section("功能设置") {
                NavigationLink { SettingsView() } label: { Label("导入设置", systemImage: "square.and.arrow.down") }
                NavigationLink { SettingsView() } label: { Label("解压设置", systemImage: "archivebox") }
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("高级设置")
    }
}
