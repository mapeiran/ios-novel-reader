import Foundation

/// 章节识别：按 Readingo 的 chapter_rules.json 规则逐行匹配
enum ChapterParser {
    static func parse(text: String, rules: [ChapterRule] = ChapterRule.enabledRules) -> [Chapter] {
        let ns = text as NSString
        guard ns.length > 0 else { return [] }

        let regexes: [NSRegularExpression] = rules.compactMap { try? NSRegularExpression(pattern: $0.rule) }

        var lineOffsets: [Int] = []
        var lines: [String] = []
        var offset = 0
        for raw in text.components(separatedBy: "\n") {
            lineOffsets.append(offset)
            lines.append(raw)
            offset += (raw as NSString).length + 1
        }

        var titles: [(offset: Int, title: String)] = []
        if !regexes.isEmpty {
            for (i, line) in lines.enumerated() {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.isEmpty || trimmed.count > 60 { continue }
                let candidates = [line, " " + trimmed, trimmed]
                var isTitle = false
                for regex in regexes {
                    for candidate in candidates {
                        let range = NSRange(location: 0, length: (candidate as NSString).length)
                        if regex.firstMatch(in: candidate, options: [], range: range) != nil {
                            isTitle = true
                            break
                        }
                    }
                    if isTitle { break }
                }
                if isTitle { titles.append((lineOffsets[i], trimmed)) }
            }
        }

        if titles.isEmpty {
            return [Chapter(index: 0, title: "全文", start: 0, end: ns.length)]
        }

        var chapters: [Chapter] = []
        if titles[0].offset > 0 {
            let prefix = ns.substring(with: NSRange(location: 0, length: titles[0].offset))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !prefix.isEmpty {
                chapters.append(Chapter(index: 0, title: "前言", start: 0, end: titles[0].offset))
            }
        }
        for (i, title) in titles.enumerated() {
            let end = i + 1 < titles.count ? titles[i + 1].offset : ns.length
            chapters.append(Chapter(index: chapters.count, title: title.title, start: title.offset, end: end))
        }
        return chapters
    }
}
