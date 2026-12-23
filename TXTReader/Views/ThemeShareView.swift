import SwiftUI
import UIKit
import CoreImage.CIFilterBuiltins
import CryptoKit

enum ThemeShareCode {
    static let prefix = "TXTREADERTHEME:"

    static func encode(_ themes: [ReaderTheme]) -> String {
        guard let data = try? JSONEncoder().encode(themes) else { return "" }
        return prefix + data.base64EncodedString()
    }

    static let encPrefix = "TXTREADERTHEME-ENC:"

    static func encodeEncrypted(_ themes: [ReaderTheme], password: String) -> String? {
        guard let data = try? JSONEncoder().encode(themes) else { return nil }
        let key = SymmetricKey(data: SHA256.hash(data: Data(password.utf8)))
        guard let sealed = try? AES.GCM.seal(data, using: key), let combined = sealed.combined else { return nil }
        return encPrefix + combined.base64EncodedString()
    }

    static func decodeEncrypted(_ code: String, password: String) -> [ReaderTheme]? {
        let t = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.hasPrefix(encPrefix), let data = Data(base64Encoded: String(t.dropFirst(encPrefix.count))) else { return nil }
        let key = SymmetricKey(data: SHA256.hash(data: Data(password.utf8)))
        guard let box = try? AES.GCM.SealedBox(combined: data),
              let plain = try? AES.GCM.open(box, using: key),
              let list = try? JSONDecoder().decode([ReaderTheme].self, from: plain) else { return nil }
        return list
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
    @State private var password = ""
    @State private var encryptedCode = ""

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

                    Divider()

                    SecureField("设置密码（生成加密分享码）", text: $password)
                        .textFieldStyle(.roundedBorder)
                    Button("生成加密分享码") {
                        if let c = ThemeShareCode.encodeEncrypted([theme], password: password) {
                            encryptedCode = c
                        }
                    }
                    .disabled(password.isEmpty)
                    if !encryptedCode.isEmpty {
                        Text(encryptedCode).font(.system(size: 10)).textSelection(.enabled).padding()
                        ShareLink("分享加密分享码", item: encryptedCode)
                    }
                }
                .padding()
            }
            .navigationTitle("主题分享码")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("关闭") { dismiss() } }
        }
    }
}
