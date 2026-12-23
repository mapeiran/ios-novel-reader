import SwiftUI

/// Readingo app_themes 色板的 SwiftUI 访问入口（随 AppTheme + 深浅色）
struct AppPalette {
    let theme: AppTheme
    let dark: Bool

    private func c(_ key: String) -> Color { theme.color(key, dark: dark) }

    var brand: Color { c("brand") }
    var onBrand: Color { c("onBrand") }
    var accentGreen: Color { c("accentGreen") }
    var background: Color { c("background") }
    var backgroundSecondary: Color { c("backgroundSecondary") }
    var backgroundGrouped: Color { c("backgroundGrouped") }
    var surface: Color { c("surface") }
    var surfaceElevated: Color { c("surfaceElevated") }
    var textPrimary: Color { c("textPrimary") }
    var textSecondary: Color { c("textSecondary") }
    var textTertiary: Color { c("textTertiary") }
    var divider: Color { c("divider") }
    var outline: Color { c("outline") }
}

private struct AppPaletteKey: EnvironmentKey {
    static let defaultValue = AppPalette(
        theme: AppTheme(id: "default", title: "Default", colors: [
            "brand": "#247DD4", "onBrand": "#FFFFFF",
            "accentGreen": "#2EA87E",
            "background": "#F8F8F8", "backgroundSecondary": "#E8EEF5", "backgroundGrouped": "#D9E3EE",
            "surface": "#FFFFFF", "surfaceElevated": "#FAFCFF",
            "textPrimary": "#17212B", "textSecondary": "#5F6B7A", "textTertiary": "#8A95A3",
            "divider": "#D0DCEA", "outline": "#C3D1E0"
        ]),
        dark: false)
}

extension EnvironmentValues {
    var appPalette: AppPalette {
        get { self[AppPaletteKey.self] }
        set { self[AppPaletteKey.self] = newValue }
    }
}

extension View {
    /// 页面背景铺满 Readingo 的 background 色
    func appPageBackground(_ palette: AppPalette) -> some View {
        self.background(palette.background.ignoresSafeArea())
    }
}
