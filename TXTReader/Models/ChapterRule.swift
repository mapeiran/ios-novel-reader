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

    static var enabledRules: [ChapterRule] { all.filter { $0.enable } }
}
