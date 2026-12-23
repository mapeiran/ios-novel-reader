import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var settings: ReaderSettings

    var body: some View {
        NavigationStack {
            List {
                Section("阅读") {
                    NavigationLink("阅读设置") {
                        ReaderSettingsContent().navigationTitle("阅读设置")
                    }
                }
                Section("关于") {
                    HStack {
                        Text("版本")
                        Spacer()
                        Text(appVersion).foregroundColor(.secondary)
                    }
                    Text("本地 TXT 阅读器")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("设置")
        }
    }

    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }
}
