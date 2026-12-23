import SwiftUI
import UIKit
import CoreImage.CIFilterBuiltins

enum ThemeShareCode {
    static let prefix = "TXTREADERTHEME:"

    static func encode(_ themes: [ReaderTheme]) -> String {
        guard let data = try? JSONEncoder().encode(themes) else { return "" }
        return prefix + data.base64EncodedString()
    }

    static func decode(_ code: String) -> [ReaderTheme]? {
        let t = code.trimmingCharacters(in: .whitespacesAndNewlines)
        let b64 = t.hasPrefix(prefix) ? String(t.dropFirst(prefix.count)) : t
        guard let data = Data(base64Encoded: b64) else { return nil }
        if let list = try? JSONDecoder().decode([ReaderTheme].self, from: data) { return list }
        if let single = try? JSONDecoder().decode(ReaderTheme.self, from: data) { return [single] }
        return nil
    }
}

enum QRCodeGenerator {
    static func image(from string: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 6, y: 6)) else { return nil }
        let context = CIContext()
        guard let cg = context.createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}

struct ThemeShareView: View {
    let theme: ReaderTheme
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    private var code: String { ThemeShareCode.encode([theme]) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let img = QRCodeGenerator.image(from: code) {
                        Image(uiImage: img)
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 220, height: 220)
                    }
                    Text(code)
                        .font(.system(size: 10))
                        .textSelection(.enabled)
                        .padding()
                    Button("复制分享码") {
                        UIPasteboard.general.string = code
                        copied = true
                    }
                    ShareLink("分享分享码", item: code)
                    if copied { Text("已复制").font(.caption).foregroundColor(.secondary) }
                }
                .padding()
            }
            .navigationTitle("主题分享码")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("关闭") { dismiss() } }
        }
    }
}
