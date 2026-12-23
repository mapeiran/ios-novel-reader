import Foundation
import LocalAuthentication
import Combine
import SwiftUI

/// 应用锁：Face ID / Touch ID / 系统密码
final class AppLockManager: ObservableObject {
    static let shared = AppLockManager()

    @Published var isLocked = false
    @Published var enabled: Bool {
        didSet { UserDefaults.standard.set(enabled, forKey: "appLockEnabled") }
    }

    private init() {
        enabled = UserDefaults.standard.bool(forKey: "appLockEnabled")
    }

    func lockIfNeeded() {
        guard enabled else { return }
        isLocked = true
        unlock()
    }

    func lock() {
        if enabled { isLocked = true }
    }

    func unlock() {
        guard isLocked else { return }
        let context = LAContext()
        var error: NSError?
        if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) {
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "解锁 TXT 阅读器") { success, _ in
                DispatchQueue.main.async {
                    if success { self.isLocked = false }
                }
            }
        } else {
            DispatchQueue.main.async { self.isLocked = false }
        }
    }
}

/// 锁屏覆盖层
struct LockScreenView: View {
    var body: some View {
        ZStack {
            Color.black.opacity(0.92).ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: "lock.fill").font(.system(size: 44)).foregroundColor(.white)
                Text("已锁定").font(.title3).foregroundColor(.white)
                Button("解锁") { AppLockManager.shared.unlock() }
                    .buttonStyle(.borderedProminent)
            }
        }
    }
}
