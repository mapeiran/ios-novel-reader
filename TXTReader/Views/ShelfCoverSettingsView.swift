import SwiftUI

/// 书架封面集（从 Readingo 资源提取的内置封面）
struct ShelfCoverSettingsView: View {
    @AppStorage("shelfDefaultCover") private var selected = ""
    @Environment(\.appPalette) private var palette

    private let cats: [(String, String)] = [
        ("默认封面", "cover_default"),
        ("小动物", "cover_animal"),
        ("小动物 2", "cover_animal2"),
        ("乡间田野", "cover_village"),
        ("城市", "cover_city"),
        ("时光", "cover_time"),
        ("海滩", "cover_seabeach"),
        ("淡彩", "cover_ancientry_light"),
        ("浓墨", "cover_ancientry_dark"),
        ("纯蓝", "cover_pure_blue"),
        ("纯红", "cover_pure_red"),
        ("纯黄", "cover_pure_yellow"),
    ]

    var body: some View {
        List {
            Section {
                Button("恢复默认（渐变封面）") { selected = "" }
                if !selected.isEmpty {
                    Text("当前：\(selected)").font(.caption).foregroundColor(.secondary)
                }
            }
            ForEach(cats, id: \.1) { c in
                Section(c.0) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
                        ForEach(1...10, id: \.self) { i in
                            let name = "\(c.1)_\(i)"
                            Button { selected = name } label: {
                                ZStack(alignment: .topTrailing) {
                                    if let path = Bundle.main.path(forResource: name, ofType: "png"),
                                       let ui = UIImage(contentsOfFile: path) {
                                        Image(uiImage: ui)
                                            .resizable()
                                            .aspectRatio(contentMode: .fill)
                                            .frame(width: 54, height: 74)
                                            .clipped()
                                            .cornerRadius(4)
                                    }
                                    if selected == name {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundColor(.white)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("书架封面")
    }
}
