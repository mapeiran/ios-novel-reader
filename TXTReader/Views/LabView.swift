import SwiftUI

/// 实验室（超级设置）
struct LabView: View {
    @EnvironmentObject var settings: ReaderSettings
    @ObservedObject private var stats = ReadingStatsStore.shared
    @Environment(\.appPalette) private var palette
    @State private var message: String?

    var body: some View {
        List {
            Section("实验功能") {
                Toggle("翻页震动反馈", isOn: $settings.labHapticFeedback)
                Text("翻页时给一个轻微震动（可能稍耗电）")
                    .font(.caption).foregroundColor(.secondary)
            }

            Section("数据") {
                Button("重置阅读统计", role: .destructive) {
                    stats.replace(with: ReadingStats())
                    stats.replaceSessions([])
                    message = "阅读统计已重置"
                }
            }

            Section {
                Text("实验室功能可能不稳定，仅供参考。")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("实验室")
        .alert("提示", isPresented: Binding(get: { message != nil },
                                           set: { if !$0 { message = nil } })) {
            Button("好", role: .cancel) { message = nil }
        } message: { Text(message ?? "") }
    }
}
