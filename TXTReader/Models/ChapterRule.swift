import Foundation

/// 章节识别规则（直接取自 Readingo 的 chapter_rules.json）
struct ChapterRule: Codable, Hashable {
    var enable: Bool
    var name: String
    var rule: String
    var example: String

    static let all: [ChapterRule] = {
        guard let url = Bundle.main.url(forResource: "chapter_rules", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([ChapterRule].self, from: data) else { return [] }
        return list
    }()

    static var enabledRules: [ChapterRule] {
        var rules = all.filter { $0.enable }
        if !rules.contains(where: { $0.name == "章节标题（带标题）" }) {
            rules.append(ChapterRule(enable: true, name: "章节标题（带标题）",
                rule: "^\\s{0,4}第\\s{0,4}[\\d〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,10}\\s{0,4}(?:章|节|卷|回|话)\\s*[、:：\\-—]?\\s*.{0,40}$",
                example: "第一章 开端"))
        }
        return rules
    }
}