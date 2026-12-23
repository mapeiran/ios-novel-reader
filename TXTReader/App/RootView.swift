import SwiftUI

struct RootView: View {
    @State private var tab = 0
    @ObservedObject private var appTheme = AppThemeStore.shared
    @ObservedObject private var readerSettings = ReaderSettings.shared
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var lock = AppLockManager.shared

    private var palette: AppPalette { AppPalette(theme: appTheme.theme, dark: colorScheme == .dark) }

    var body: some View {
        TabView(selection: $tab) {
            BookshelfView()
                .tabItem { Label("书架", systemImage: "books.vertical.fill") }
                .tag(0)
            if readerSettings.showProfileTab {
                ProfileView()
                    .tabItem { Label("我的", systemImage: "person.fill") }
                    .tag(1)
            }
            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape.fill") }
                .tag(2)
        }
        .tint(appTheme.theme.color("brand", dark: colorScheme == .dark))
        .toolbarBackground(palette.background, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .environment(\.appPalette, palette)
        .overlay { if lock.isLocked { LockScreenView() } }
        .onAppear { lock.lockIfNeeded() }
        .onChange(of: scenePhase) { phase in
            if phase == .background { lock.lock() }
            else if phase == .active { lock.unlock() }
        }
    }
}
