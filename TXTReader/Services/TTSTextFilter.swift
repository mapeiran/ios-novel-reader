import Foundation

/// 听书文本过滤：文字替换（旧=新 每行一条）+ 特殊字符（每行一条，自动删除）
enum TTSTextFilter {
    static func apply(_ text: String, replacements: String, specialChars: String) -> String {
        var t = text

        for rawLine in replacements.split(whereSeparator: { $0.isNewline }) {
            let line = rawLine.replacingOccurrences(of: "＝", with: "=").trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, let eq = line.firstIndex(of: "=") else { continue }
            let old = String(line[..<eq]).trimmingCharacters(in: .whitespaces)
            let new = String(line[line.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
            guard !old.isEmpty else { continue }
            t = t.replacingOccurrences(of: old, with: new)
        }

        for rawLine in specialChars.split(whereSeparator: { $0.isNewline }) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            t = t.replacingOccurrences(of: line, with: "")
            for token in line.split(whereSeparator: { " ,，、".contains($0) }) {
                t = t.replacingOccurrences(of: String(token), with: "")
            }
        }
        return t
    }
}
