import Foundation
import CoreText
import UIKit

struct ImportedFont: Codable, Identifiable, Hashable {
    var id: String { postScriptName }
    var name: String
    var fileName: String
    var postScriptName: String
}

enum FontImportError: LocalizedError {
    case noFont
    case registerFailed(String)

    var errorDescription: String? {
        switch self {
        case .noFont: return "无法解析字体文件"
        case .registerFailed(let msg): return "字体注册失败：\(msg)"
        }
    }
}

/// 字体管理：导入 .ttf/.otf，注册到系统并在阅读设置里可选
final class FontStore: ObservableObject {
    static let shared = FontStore()

    @Published private(set) var importedFonts: [ImportedFont] = []
    let directory: URL

    private var listURL: URL { directory.appendingPathComponent("fonts.json") }

    init() {
        let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        directory = base.appendingPathComponent("TXTReader/Fonts", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        if let data = try? Data(contentsOf: listURL),
           let list = try? JSONDecoder().decode([ImportedFont].self, from: data) {
            importedFonts = list
        }
        for f in importedFonts {
            let url = directory.appendingPathComponent(f.fileName)
            if FileManager.default.fileExists(atPath: url.path) {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
    }

    func importFont(from source: URL) throws -> ImportedFont {
        let accessed = source.startAccessingSecurityScopedResource()
        defer { if accessed { source.stopAccessingSecurityScopedResource() } }

        let dest = directory.appendingPathComponent(source.lastPathComponent)
        try? FileManager.default.removeItem(at: dest)
        try FileManager.default.copyItem(at: source, to: dest)

        var cfError: Unmanaged<CFError>?
        let ok = CTFontManagerRegisterFontsForURL(dest as CFURL, .process, &cfError)
        if !ok, let err = cfError?.takeRetainedValue() {
            throw FontImportError.registerFailed(err.localizedDescription)
        }

        let descriptors = CTFontManagerCreateFontDescriptorsFromURL(dest as CFURL) as? [CTFontDescriptor] ?? []
        guard let desc = descriptors.first else { throw FontImportError.noFont }

        let family = CTFontDescriptorCopyAttribute(desc, kCTFontFamilyNameAttribute) as? String
            ?? source.deletingPathExtension().lastPathComponent
        let ps = CTFontDescriptorCopyAttribute(desc, kCTFontNameAttribute) as? String ?? family

        let font = ImportedFont(name: family, fileName: dest.lastPathComponent, postScriptName: ps)
        if !importedFonts.contains(where: { $0.postScriptName == ps }) {
            importedFonts.append(font)
            save()
        }
        return font
    }

    func delete(_ font: ImportedFont) {
        let url = directory.appendingPathComponent(font.fileName)
        CTFontManagerUnregisterFontsForURL(url as CFURL, .process, nil)
        try? FileManager.default.removeItem(at: url)
        importedFonts.removeAll { $0.postScriptName == font.postScriptName }
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(importedFonts) {
            try? data.write(to: listURL, options: .atomic)
        }
    }

    /// 系统里的中文字体（简选）
    static var chineseSystemFonts: [(family: String, postScript: String)] {
        let names = UIFont.familyNames.filter { fam in
            let l = fam.lowercased()
            return l.contains("pingfang") || l.contains("song") || l.contains("kai")
                || l.contains("hei") || l.contains("yuan") || l.contains("hiragino")
                || l.contains("noto") || l.contains("lanting")
        }.sorted()
        return names.compactMap { fam in
            guard let ps = UIFont.fontNames(forFamilyName: fam).first else { return nil }
            return (fam, ps)
        }
    }
}
