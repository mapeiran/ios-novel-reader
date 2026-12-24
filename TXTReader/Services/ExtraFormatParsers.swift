import Foundation
import UIKit

/// Markdown / RTF / FB2 → 文本
enum ExtraFormatParsers {

    // MARK: - Markdown

    static func markdownSections(_ md: String) -> [(title: String, body: String)] {
        var sections: [(String, String)] = []
        var curTitle = ""
        var cur: [String] = []

        func flush() {
            let body = cur.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !body.isEmpty || !curTitle.isEmpty { sections.append((curTitle, body)) }
            cur = []
            curTitle = ""
        }

        for raw in md.components(separatedBy: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("#") {
                let t = line.drop(while: { $0 == "#" }).trimmingCharacters(in: .whitespaces)
                if !t.isEmpty {
                    flush()
                    curTitle = t
                    continue
                }
            }
            if line == "---" || line == "***" { continue }
            cur.append(cleanInline(raw))
        }
        flush()
        return sections.filter { !$0.1.isEmpty }
    }

    static func markdownPlain(_ md: String) -> String {
        md.components(separatedBy: "\n").map { cleanInline($0) }.joined(separator: "\n")
    }

    static func cleanInline(_ s: String) -> String {
        var t = s
        let patterns: [(String, String)] = [
            (#"!\[([^\]]*)\]\([^)]*\)"#, "$1"),
            (#"\[([^\]]+)\]\([^)]*\)"#, "$1"),
            (#"`{1,3}"#, ""),
            (#"(\*\*|__|~~)"#, ""),
            (#"(^|\s)[*_]([^*_]+)[*_]"#, "$1$2"),
            (#"^\s{0,3}(>\s?|[-*+] |\d+\. )"#, "")
        ]
        for (p, r) in patterns {
            t = t.replacingOccurrences(of: p, with: r, options: .regularExpression)
        }
        return t
    }

    // MARK: - RTF

    static func rtfText(data: Data) -> String? {
        guard let attr = try? NSAttributedString(data: data,
                                                 options: [.documentType: NSAttributedString.DocumentType.rtf],
                                                 documentAttributes: nil) else { return nil }
        return attr.string
    }

    // MARK: - FB2 (FictionBook XML)

    static func fb2Text(_ xml: String) -> String {
        var s = xml
        if let m = firstGroup(s, "(?is)<body[^>]*>([\\s\\S]*)</body>") { s = m }
        s = s.replacingOccurrences(of: "(?is)<binary[^>]*>.*?</binary>", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "(?i)</(p|v|subtitle|title|section)>", with: "\n", options: .regularExpression)
        s = s.replacingOccurrences(of: "(?i)<br\\s*/?>", with: "\n", options: .regularExpression)
        s = s.replacingOccurrences(of: "(?is)<[^>]+>", with: "", options: .regularExpression)
        s = decodeBasicEntities(s)
        let lines = s.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        return lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func decodeBasicEntities(_ s: String) -> String {
        var t = s
        let map = ["&lt;": "<", "&gt;": ">", "&quot;": "\"", "&apos;": "'", "&nbsp;": " ", "&amp;": "&"]
        for (k, v) in map { t = t.replacingOccurrences(of: k, with: v) }
        if let re = try? NSRegularExpression(pattern: "&#(?:[xX]([0-9A-Fa-f]+)|([0-9]+));") {
            let ns = NSMutableString(string: t)
            for m in re.matches(in: t, range: NSRange(location: 0, length: ns.length)).reversed() {
                let hex = m.range(at: 1).location != NSNotFound ? ns.substring(with: m.range(at: 1)) : nil
                let num = m.range(at: 2).location != NSNotFound ? ns.substring(with: m.range(at: 2)) : nil
                let v: UInt32? = hex.flatMap { UInt32($0, radix: 16) } ?? num.flatMap { UInt32($0) }
                if let v, let sc = Unicode.Scalar(v) { ns.replaceCharacters(in: m.range, with: String(sc)) }
            }
            t = ns as String
        }
        return t
    }

    private static func firstGroup(_ text: String, _ pattern: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: []) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let m = re.firstMatch(in: text, range: range), m.numberOfRanges > 1 else { return nil }
        return Range(m.range(at: 1), in: text).map { String(text[$0]) }
    }
}
