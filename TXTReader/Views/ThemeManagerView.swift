import SwiftUI
import UniformTypeIdentifiers

struct ThemeDocument: FileDocument {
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

/// 阅读主题管理：导入/导出 reader_themes JSON、删除自定义主题
struct ThemeManagerView: View {
    @Environment(\.appPalette) private var palette
    @EnvironmentObject var settings: ReaderSettings
    @ObservedObject var store = ReaderThemeStore.shared
    @State private var showImporter = false
    @State private var showExporter = false
    @State private var exportDoc: ThemeDocument?
    @State private var message: String?
    @State private var shareCode = ""
    @State private var showShareView = false
    @State private var showEditor = false
    @State private var editingTheme: ReaderTheme?
    @State private var showPasswordPrompt = false
    @State private var pendingEncCode = ""
    @State private var codePassword = ""

    var body: some View {
        List {
            Section("内置主题") {
                ForEach(ReaderTheme.all) { theme in
                    row(theme, deletable: false)
                }
            }
            Section("自定义主题") {
                if store.customThemes.isEmpty {
                    Text("暂无自定义主题").foregroundColor(.secondary)
                }
                ForEach(store.customThemes) { theme in
                    row(theme, deletable: true)
                }
            }
            Section {
                Button("新建自定义主题") { editingTheme = nil; showEditor = true }
                Button("导入主题 JSON") { showImporter = true }
                Button("导出当前主题") { exportCurrent() }
                Button("生成当前主题分享码 / 二维码") { showShareView = true }
                HStack {
                    TextField("粘贴主题分享码…", text: $shareCode)
                    Button("导入") { importShareCode() }
                        .disabled(shareCode.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            Section {
                Text("主题 JSON 格式与 Readingo 的 reader_themes.json 一致：可含单个主题对象或主题数组。")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .sheet(isPresented: $showShareView) { ThemeShareView(theme: settings.theme) }
        .sheet(isPresented: $showEditor) { ThemeEditorView(original: editingTheme).environmentObject(settings) }
        .navigationTitle("主题管理")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json], allowsMultipleSelection: false) { result in
            handleImport(result)
        }
        .fileExporter(isPresented: $showExporter, document: exportDoc, contentType: .json,
                      defaultFilename: "reader-theme-\(settings.themeKey)") { _ in }
        .alert("输入密码", isPresented: $showPasswordPrompt) {
            SecureField("密码", text: $codePassword)
            Button("解密") { decryptSharedCode() }
            Button("取消", role: .cancel) {}
        }
        .alert("提示", isPresented: Binding(get: { message != nil },
                                           set: { if !$0 { message = nil } })) {
            Button("好", role: .cancel) { message = nil }
        } message: { Text(message ?? "") }
    }

    private func row(_ theme: ReaderTheme, deletable: Bool) -> some View {
        Button { settings.themeKey = theme.key } label: {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color(theme.backgroundUIColor))
                    .frame(width: 36, height: 28)
                    .overlay(Text("Aa").font(.caption2).foregroundColor(Color(theme.textUIColor)))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.25)))
                Text(theme.title)
                Spacer()
                if settings.themeKey == theme.key {
                    Image(systemName: "checkmark").foregroundColor(.accentColor)
                }
            }
        }
        .foregroundColor(.primary)
        .swipeActions(edge: .trailing) {
            if deletable {
                Button(role: .destructive) { store.remove(theme) } label: { Label("删除", systemImage: "trash") }
                Button { editingTheme = theme; showEditor = true } label: { Label("编辑", systemImage: "pencil") }
            }
            Button { _ = store.duplicate(theme) } label: { Label("复制", systemImage: "plus.square.on.square") }
        }
    }

    private func importShareCode() {
        let raw = shareCode.trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.hasPrefix(ThemeShareCode.encPrefix) {
            pendingEncCode = raw
            codePassword = ""
            showPasswordPrompt = true
            return
        }
        guard let list = ThemeShareCode.decode(raw),
              let data = try? JSONEncoder().encode(list) else {
            message = "分享码无效"
            return
        }
        do {
            let count = try store.importThemes(from: data)
            if settings.themeApplyOnImport, let t = store.customThemes.last { settings.themeKey = t.key }
            message = "已从分享码导入 \(count) 个主题"
            shareCode = ""
        } catch {
            message = "导入失败：\(error.localizedDescription)"
        }
    }

    private func decryptSharedCode() {
        guard let list = ThemeShareCode.decodeEncrypted(pendingEncCode, password: codePassword),
              let data = try? JSONEncoder().encode(list) else {
            message = "密码错误或分享码无效"
            return
        }
        do {
            let count = try store.importThemes(from: data)
            if settings.themeApplyOnImport, let t = store.customThemes.last { settings.themeKey = t.key }
            message = "已从加密分享码导入 \(count) 个主题"
            shareCode = ""
        } catch {
            message = "导入失败：\(error.localizedDescription)"
        }
    }

    private func exportCurrent() {
        guard let data = store.exportData(for: settings.theme) else { return }
        exportDoc = ThemeDocument(data: data)
        showExporter = true
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            message = "导入失败：\(error.localizedDescription)"
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                let count = try store.importThemes(from: data)
                if settings.themeApplyOnImport, let t = store.customThemes.last { settings.themeKey = t.key }
                message = "已导入 \(count) 个主题"
            } catch {
                message = "导入失败：\(error.localizedDescription)"
            }
        }
    }
}
