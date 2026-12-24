import SwiftUI
import UniformTypeIdentifiers

/// iCloud Drive 入口：通过系统文件选择器从 iCloud Drive 导入 / 导出备份
struct ICloudView: View {
    @Environment(\.appPalette) private var palette
    @EnvironmentObject var library: LibraryStore
    @State private var showImporter = false
    @State private var showExporter = false
    @State private var backupDoc: BackupDocument?
    @State private var message: String?
    @State private var importing = false

    private var iCloudAvailable: Bool {
        FileManager.default.ubiquityIdentityToken != nil
    }

    private var importTypes: [UTType] {
        var types: [UTType] = [.plainText, .text, .epub, .html, .zip]
        for ext in ["docx", "md", "markdown", "rtf", "fb2", "htm", "xhtml"] {
            if let t = UTType(filenameExtension: ext), !types.contains(t) { types.append(t) }
        }
        return types
    }

    var body: some View {
        List {
            Section("iCloud") {
                HStack {
                    Text("iCloud 状态")
                    Spacer()
                    Text(iCloudAvailable ? "已登录" : "未登录")
                        .foregroundColor(.secondary)
                }
            }
            Section("iCloud Drive") {
                Button("从 iCloud Drive 导入图书") { showImporter = true }
                Button("导出备份到 iCloud Drive") { exportBackup() }
                Text("在系统文件选择器里选择「iCloud Drive」位置即可。备份为 JSON，可在其它设备「设置 → 备份与恢复 → 导入备份」恢复。")
                    .font(.caption).foregroundColor(.secondary)
            }
            Section {
                Text("说明：本 App 未申请专属 iCloud 容器（需开发者账号 iCloud 能力），因此 iCloud 能力通过系统文件选择器 + iCloud Drive 完成。")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("iCloud")
        .navigationBarTitleDisplayMode(.inline)
        .overlay { if importing { ProgressView("导入中…").padding(20).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12)) } }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: importTypes, allowsMultipleSelection: true) { result in
            handleImport(result)
        }
        .fileExporter(isPresented: $showExporter, document: backupDoc, contentType: .json,
                      defaultFilename: "TXTReaderBackup") { result in
            if case .failure(let e) = result { message = "导出失败：\(e.localizedDescription)" }
        }
        .alert("提示", isPresented: Binding(get: { message != nil },
                                           set: { if !$0 { message = nil } })) {
            Button("好", role: .cancel) { message = nil }
        } message: { Text(message ?? "") }
    }

    private func exportBackup() {
        do {
            let data = try BackupService.makeBackup(library: library)
            backupDoc = BackupDocument(data: data)
            showExporter = true
        } catch {
            message = "导出失败：\(error.localizedDescription)"
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            message = "导入失败：\(error.localizedDescription)"
        case .success(let urls):
            guard !urls.isEmpty else { return }
            importing = true
            Task {
                let service = BookImportService(storage: library.storage)
                var ok = 0
                var fail = 0
                for url in urls {
                    do {
                        let (book, chapters) = try await service.importFile(from: url)
                        await MainActor.run { library.add(book, chapters: chapters) }
                        ok += 1
                    } catch {
                        fail += 1
                    }
                }
                await MainActor.run {
                    importing = false
                    if fail > 0 { message = "成功 \(ok) 本，失败 \(fail) 本" }
                    else if ok > 0 { message = "已导入 \(ok) 本" }
                }
            }
        }
    }
}
