import SwiftUI

struct RootView: View {
    @ObservedObject private var appTheme = AppThemeStore.shared
    @ObservedObject private var readerSettings = ReaderSettings.shared
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var lock = AppLockManager.shared

    private var palette: AppPalette { AppPalette(theme: appTheme.theme, dark: colorScheme == .dark) }

    var body: some View {
        ReadingoShellView()
            .tint(appTheme.theme.color("brand", dark: colorScheme == .dark))
            .environment(\.appPalette, palette)
            .overlay { if lock.isLocked { LockScreenView() } }
            .onAppear { lock.lockIfNeeded() }
            .onChange(of: scenePhase) { phase in
                if phase == .background { lock.lock() }
                else if phase == .active { lock.unlock() }
            }
    }
}
