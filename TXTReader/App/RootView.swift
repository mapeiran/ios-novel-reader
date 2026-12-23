import SwiftUI

struct RootView: View {
    @State private var tab = 0
    @ObservedObject private var appTheme = AppThemeStore.shared
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        TabView(selection: $tab) {
            BookshelfView()
                .tabItem { Label("书架", systemImage: "books.vertical.fill") }
                .tag(0)
            ProfileView()
                .tabItem { Label("我的", systemImage: "person.fill") }
                .tag(1)
            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape.fill") }
                .tag(2)
        }
        .tint(appTheme.theme.color("brand", dark: colorScheme == .dark))
    }
}
