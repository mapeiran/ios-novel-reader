import SwiftUI
import UIKit
import PhotosUI

/// App 界面主题（取自 Readingo app_themes.json：7 套，含 light/dark 色）
struct AppTheme: Codable, Identifiable, Hashable {
    var id: String
    var title: String
    var colors: [String: String]

    static let all: [AppTheme] = loadAll()

    private static func loadAll() -> [AppTheme] {
        guard let url = Bundle.main.url(forResource: "app_themes", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        struct File: Codable { var themes: [AppTheme] }
        return (try? JSONDecoder().decode(File.self, from: data))?.themes ?? []
    }

    func hex(_ key: String, dark: Bool) -> String {
        if dark, let d = colors[key + "Dark"] { return d }
        return colors[key] ?? "#000000"
    }

    func uiColor(_ key: String, dark: Bool) -> UIColor {
        UIColor(hexString: hex(key, dark: dark)) ?? .label
    }

    func color(_ key: String, dark: Bool) -> Color {
        Color(uiColor(key, dark: dark))
    }
}

final class AppThemeStore: ObservableObject {
    static let shared = AppThemeStore()

    @Published var selectedID: String {
        didSet { UserDefaults.standard.set(selectedID, forKey: "appThemeID") }
    }

    /// 每个 App 主题关联的阅读字体 postscript name（可选）
    @Published var associatedFonts: [String: String] = [:] {
        didSet { UserDefaults.standard.set(associatedFonts, forKey: "appThemeFonts") }
    }

    init() {
        selectedID = UserDefaults.standard.string(forKey: "appThemeID") ?? "default"
        associatedFonts = (UserDefaults.standard.dictionary(forKey: "appThemeFonts") as? [String: String]) ?? [:]
    }

    var theme: AppTheme {
        AppTheme.all.first { $0.id == selectedID }
            ?? AppTheme.all.first
            ?? AppTheme(id: "default", title: "Default", colors: [:])
    }
}

/// 外观主题选择页
struct AppThemeSettingsView: View {
    @Environment(\.appPalette) private var palette
    @EnvironmentObject var settings: ReaderSettings
    @ObservedObject var store = AppThemeStore.shared
    @ObservedObject private var header = ShelfHeaderStore.shared
    @Environment(\.colorScheme) private var scheme
    @State private var photoItem: PhotosPickerItem?
    @AppStorage("shelfLayout") private var shelfLayout: ShelfLayoutMode = .grid
    @State private var currentIcon: String? = UIApplication.shared.alternateIconName

    private var dark: Bool { scheme == .dark }

    private func selectTheme(_ theme: AppTheme) {
        store.selectedID = theme.id
        if let font = store.associatedFonts[theme.id], !font.isEmpty {
            settings.fontName = font
        }
        if settings.themeUseAssociatedReaderTheme {
            let key = scheme == .dark ? settings.themeNightReaderTheme : settings.themeDayReaderTheme
            if !key.isEmpty { settings.themeKey = key }
        }
    }

    var body: some View {
        List {
            Section("书架") {
                Toggle("书架顶部显示分类", isOn: $settings.shelfTopShowCategories)
                Picker("书架顶部视图", selection: $settings.shelfTopView) {
                    Text("默认").tag("默认"); Text("隐藏").tag("隐藏")
                }
                NavigationLink("更多书架设置") { ShelfSettingsView() }
                Picker("阅读菜单样式", selection: $settings.readerMenuStyle) {
                    Text("现代样式").tag("现代样式"); Text("传统样式").tag("传统样式")
                }
                NavigationLink("书架封面") { ShelfCoverSettingsView() }
                Picker("顶栏样式", selection: $settings.topBarStyle) {
                    Text("大标题").tag("大标题"); Text("传统样式").tag("传统样式")
                }
                Picker("顶栏下拉菜单样式", selection: $settings.topBarDropdownStyle) {
                    Text("现代样式").tag("现代样式"); Text("传统样式").tag("传统样式")
                }
                Toggle("书架动效", isOn: $settings.shelfAnimation)
                Toggle("封面显示圆角", isOn: $settings.shelfCoverCorner)
                Toggle("封面显示阴影", isOn: $settings.shelfCoverShadow)
                Picker("书架列表样式", selection: $shelfLayout) {
                    ForEach(ShelfLayoutMode.allCases) { Text($0.rawValue).tag($0) }
                }
                if let data = header.imageData, let ui = UIImage(data: data) {
                    Image(uiImage: ui)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 110)
                        .frame(maxWidth: .infinity)
                        .clipped()
                        .cornerRadius(8)
                }
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Text("书架头图")
                }
                if header.imageData != nil {
                    Button("移除头图", role: .destructive) { header.clear() }
                }
            }

            Section("主题") {
                NavigationLink("更多主题设置") { ThemeSettingsView() }
                ForEach(AppTheme.all) { theme in
                    Button { selectTheme(theme) } label: {
                        HStack(spacing: 12) {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(theme.color("brand", dark: dark))
                                .frame(width: 36, height: 36)
                                .overlay(
                                    Text("Aa")
                                        .font(.caption.bold())
                                        .foregroundColor(theme.color("onBrand", dark: dark))
                                )
                            VStack(alignment: .leading, spacing: 4) {
                                Text(theme.title).foregroundColor(.primary)
                                HStack(spacing: 4) {
                                    ForEach(["background", "surface", "textPrimary"], id: \.self) { key in
                                        RoundedRectangle(cornerRadius: 3)
                                            .fill(theme.color(key, dark: dark))
                                            .frame(width: 18, height: 10)
                                    }
                                }
                            }
                            Spacer()
                            if store.selectedID == theme.id {
                                Image(systemName: "checkmark").foregroundColor(.accentColor)
                            }
                        }
                    }
                }
                Picker("关联字体（选择该主题时自动应用）", selection: Binding(
                    get: { store.associatedFonts[store.selectedID] ?? "" },
                    set: { store.associatedFonts[store.selectedID] = $0 })) {
                    Text("未设置").tag("")
                    ForEach(FontStore.chineseSystemFonts, id: \.postScript) { f in
                        Text(f.family).tag(f.postScript)
                    }
                    ForEach(FontStore.shared.importedFonts) { f in
                        Text(f.name).tag(f.postScriptName)
                    }
                }
                Text("外观主题影响应用界面（强调色等）；正文配色在「阅读设置 → 阅读主题」中单独设置。")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Section("外观设置") {
                ForEach(AppIconManager.options) { opt in
                    Button {
                        AppIconManager.set(opt.name)
                        currentIcon = opt.name
                    } label: {
                        HStack {
                            Text(opt.title)
                            Spacer()
                            if currentIcon == opt.name { Image(systemName: "checkmark").foregroundColor(.accentColor) }
                        }
                    }
                    .foregroundColor(.primary)
                }
                Toggle("显示「我的」标签", isOn: $settings.showProfileTab)
            }
        }
        .onChange(of: photoItem) { item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    header.setImage(data)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("外观设置")
        .navigationBarTitleDisplayMode(.inline)
    }
}