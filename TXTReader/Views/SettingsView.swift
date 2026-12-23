import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct SettingsView: View {
    @EnvironmentObject var settings: ReaderSettings
    @EnvironmentObject var library: LibraryStore
    @ObservedObject private var appLock = AppLockManager.shared
    @Environment(\.appPalette) private var palette

    @State private var backupDocument: BackupDocument?
    @State private var showExporter = false
    @State private var showBackupImporter = false
    @State private var backupMessage: String?

    var body: some View {
        NavigationStack {
            List {
                Section("安全") {
                    Toggle("启动密码", isOn: $appLock.enabled)
                }
                Section("外观设置") {
                    Button("多语言") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    Text("iOS 的「设置 → TXT阅读器 → 语言」可切换 App 语言（系统支持中/英）")
                        .font(.caption).foregroundColor(.secondary)
                }
                Section("习惯") {
                    Toggle("自动打开上次阅读文件", isOn: $settings.autoOpenLastRead)
                }
                Section("阅读") {
                    NavigationLink("阅读设置") {
                        ReaderSettingsContent().navigationTitle("阅读设置")
                    }
                    NavigationLink("外观设置") { AppThemeSettingsView() }
                }
                Section("iCloud") {
                    NavigationLink("iCloud Drive") { ICloudView() }
                }
                Section("网络书库") {
                    NavigationLink("WebDAV") { WebDAVHomeView() }
                    NavigationLink("OPDS 书库") { OPDSHomeView() }
                }
                Section("管理") {
                    NavigationLink("作者管理") { AuthorListView() }
                    NavigationLink("标签管理") { TagListView() }
                    NavigationLink("书籍合并") { BookMergeView() }
                }
                Section("TXT 工具") {
                    NavigationLink("TXT 编辑 / 合并 / 拆分") { TXToolsView() }
                }
                Section("备份与恢复") {
                    Button("导出备份") { exportBackup() }
                    Button("导入备份") { showBackupImporter = true }
                    Text("备份包含书库、正文、章节、书签、阅读进度与统计")
                        .font(.caption).foregroundColor(.secondary)
                }
                Section("实验室") {
                    NavigationLink("实验室（超级设置）") { LabView() }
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
            .scrollContentBackground(.hidden)
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("软件设置")
            .fileExporter(isPresented: $showExporter, document: backupDocument,
                          contentType: .json, defaultFilename: backupFilename) { result in
                if case .failure(let error) = result {
                    backupMessage = "导出失败：\(error.localizedDescription)"
                }
            }
            .fileImporter(isPresented: $showBackupImporter, allowedContentTypes: [.json],
                          allowsMultipleSelection: false) { result in
                handleBackupImport(result)
            }
            .alert("提示", isPresented: Binding(get: { backupMessage != nil },
                                               set: { if !$0 { backupMessage = nil } })) {
                Button("好", role: .cancel) { backupMessage = nil }
            } message: { Text(backupMessage ?? "") }
        }
    }

    private var backupFilename: String {
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd-HHmm"
        return "TXTReaderBackup-" + f.string(from: Date())
    }

    private func exportBackup() {
        do {
            let data = try BackupService.makeBackup(library: library)
            backupDocument = BackupDocument(data: data)
            showExporter = true
        } catch {
            backupMessage = "导出失败：\(error.localizedDescription)"
        }
    }

    private func handleBackupImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            backupMessage = "导入失败：\(error.localizedDescription)"
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                try BackupService.restore(data: data, library: library)
                backupMessage = "已恢复 \(library.books.count) 本书"
            } catch {
                backupMessage = "恢复失败：\(error.localizedDescription)"
            }
        }
    }

    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }
}
