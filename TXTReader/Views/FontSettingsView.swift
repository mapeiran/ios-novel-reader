import SwiftUI
import UniformTypeIdentifiers

/// 字体管理：系统字体选择 + 导入字体（.ttf/.otf）
struct FontSettingsView: View {
    @Environment(\.appPalette) private var palette
    @EnvironmentObject var settings: ReaderSettings
    @ObservedObject var store = FontStore.shared
    @State private var showImporter = false
    @State private var message: String?

    var body: some View {
        List {
            Section("当前字体") {
                HStack {
                    Text(settings.fontName.isEmpty ? "系统默认" : displayName(settings.fontName))
                    Spacer()
                    Text("Aa 阅读")
                        .font(settings.fontName.isEmpty ? .body : .custom(settings.fontName, size: 18))
                }
            }

            Section("系统字体") {
                fontRow(title: "系统默认", postScript: "")
                ForEach(FontStore.chineseSystemFonts, id: \.postScript) { f in
                    fontRow(title: f.family, postScript: f.postScript)
                }
            }

            Section("导入字体") {
                if store.importedFonts.isEmpty {
                    Text("暂无导入字体").foregroundColor(.secondary)
                }
                ForEach(store.importedFonts) { f in
                    Button {
                        settings.fontName = f.postScriptName
                    } label: {
                        HStack {
                            Text(f.name).font(.custom(f.postScriptName, size: 17))
                            Spacer()
                            if settings.fontName == f.postScriptName {
                                Image(systemName: "checkmark").foregroundColor(.accentColor)
                            }
                        }
                    }
                    .foregroundColor(.primary)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) { store.delete(f) } label: { Label("删除", systemImage: "trash") }
                    }
                }
                Button("导入字体（.ttf / .otf）") { showImporter = true }
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("字体管理")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $showImporter, allowedContentTypes: allowedTypes, allowsMultipleSelection: false) { result in
            handleImport(result)
        }
        .alert("提示", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("好", role: .cancel) { message = nil }
        } message: { Text(message ?? "") }
    }

    private var allowedTypes: [UTType] {
        var types: [UTType] = [.font]
        if let ttf = UTType(filenameExtension: "ttf") { types.append(ttf) }
        if let otf = UTType(filenameExtension: "otf") { types.append(otf) }
        return types
    }

    private func displayName(_ postScript: String) -> String {
        if let f = store.importedFonts.first(where: { $0.postScriptName == postScript }) { return f.name }
        if let f = FontStore.chineseSystemFonts.first(where: { $0.postScript == postScript }) { return f.family }
        return postScript
    }

    private func fontRow(title: String, postScript: String) -> some View {
        Button { settings.fontName = postScript } label: {
            HStack {
                if postScript.isEmpty {
                    Text(title)
                } else {
                    Text(title).font(.custom(postScript, size: 17))
                }
                Spacer()
                if settings.fontName == postScript {
                    Image(systemName: "checkmark").foregroundColor(.accentColor)
                }
            }
        }
        .foregroundColor(.primary)
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            message = "导入失败：\(error.localizedDescription)"
        case .success(let urls):
            guard let url = urls.first else { return }
            do {
                let font = try store.importFont(from: url)
                settings.fontName = font.postScriptName
                message = "已导入字体：\(font.name)"
            } catch {
                message = "导入失败：\(error.localizedDescription)"
            }
        }
    }
}
