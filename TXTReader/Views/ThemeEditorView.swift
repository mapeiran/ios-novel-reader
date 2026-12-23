import SwiftUI
import UIKit

extension UIColor {
    var hexRGB: String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }
}

/// 新建 / 编辑阅读主题（颜色 + 名称）
struct ThemeEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var settings: ReaderSettings
    @ObservedObject private var store = ReaderThemeStore.shared

    let original: ReaderTheme?
    @State private var title = ""
    @State private var textColor = Color.black
    @State private var backgroundColor = Color.white
    @State private var loaded = false

    var body: some View {
        Form {
            Section("主题名称") {
                TextField("主题名", text: $title)
            }
            Section("颜色") {
                ColorPicker("文字颜色", selection: $textColor, supportsOpacity: false)
                ColorPicker("背景颜色", selection: $backgroundColor, supportsOpacity: false)
                RoundedRectangle(cornerRadius: 10)
                    .fill(backgroundColor)
                    .frame(height: 80)
                    .overlay(Text("示例文字 Aa 123").foregroundColor(textColor))
            }
            Section {
                Button("保存") { save() }
            }
        }
        .navigationTitle(original == nil ? "新建主题" : "编辑主题")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: load)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let t = original {
            title = t.title
            textColor = Color(UIColor(hexString: t.textColor) ?? .black)
            backgroundColor = Color(UIColor(hexString: t.backgroundColor) ?? .white)
        }
    }

    private func save() {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let tc = UIColor(textColor).hexRGB
        let bc = UIColor(backgroundColor).hexRGB

        var t: ReaderTheme
        if let o = original, store.customThemes.contains(where: { $0.key == o.key }) {
            t = o
            t.title = name.isEmpty ? o.title : name
            t.textColor = tc
            t.backgroundColor = bc
        } else {
            t = ReaderTheme(key: "custom-" + String(Int(Date().timeIntervalSince1970 * 1000)),
                            title: name.isEmpty ? "我的主题" : name,
                            textColor: tc, backgroundColor: bc)
        }
        store.upsert(t)
        settings.themeKey = t.key
        dismiss()
    }
}
