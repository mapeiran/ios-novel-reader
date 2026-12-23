import SwiftUI
import UIKit

/// 漫画阅读器：zip 里的图片按文件名排序，横向分页
struct ComicReaderView: View {
    let book: Book
    @Environment(\.dismiss) private var dismiss
    @State private var images: [UIImage] = []
    @State private var index = 0
    @State private var loading = true

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if loading {
                ProgressView().tint(.white)
            } else if images.isEmpty {
                Text("没有可显示的图片").foregroundColor(.white)
            } else {
                TabView(selection: $index) {
                    ForEach(Array(images.enumerated()), id: \.offset) { i, image in
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .tag(i)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }

            VStack {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title)
                            .foregroundColor(.white.opacity(0.85))
                    }
                    Spacer()
                    if !images.isEmpty {
                        Text("\(index + 1) / \(images.count)")
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.8))
                    }
                }
                .padding(.horizontal, 16)
                Spacer()
            }
            .padding(.top, 8)
        }
        .task { load() }
    }

    private func load() {
        guard loading else { return }
        defer { loading = false }
        let url = URL(fileURLWithPath: book.filePath)
        guard let data = try? Data(contentsOf: url), let zip = try? ZipReader(data: data) else { return }
        let names = zip.names.filter {
            let ext = ($0 as NSString).pathExtension.lowercased()
            return ["jpg", "jpeg", "png", "webp", "gif"].contains(ext)
                && !$0.hasPrefix("__MACOSX") && !$0.contains("/.")
        }.sorted()
        images = names.compactMap { n in zip.data(for: n).flatMap { UIImage(data: $0) } }
    }
}
