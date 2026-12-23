import SwiftUI
import UIKit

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

    init() {
        selectedID = UserDefaults.standard.string(forKey: "appThemeID") ?? "default"
    }

    var theme: AppTheme {
        AppTheme.all.first { $0.id == selectedID }
            ?? AppTheme.all.first
            ?? AppTheme(id: "default", title: "Default", colors: [:])
    }
}

/// 外观主题选择页
struct AppThemeSettingsView: View {
    @ObservedObject var store = AppThemeStore.shared
    @Environment(\.colorScheme) private var scheme

    private var dark: Bool { scheme == .dark }

    var body: some View {
        List {
            Section("选择外观主题") {
                ForEach(AppTheme.all) { theme in
                    Button { store.selectedID = theme.id } label: {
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
            }
            Section {
                Text("外观主题影响应用界面（强调色等）；正文配色在「阅读设置 → 阅读主题」中单独设置。")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .navigationTitle("外观主题")
        .navigationBarTitleDisplayMode(.inline)
    }
}
