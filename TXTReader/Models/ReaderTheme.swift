import UIKit

/// 阅读主题（直接取自 Readingo 的 reader_themes.json）
struct ReaderTheme: Codable, Identifiable, Hashable {
    var key: String
    var title: String
    var themeSource: Int?
    var themeType: Int?
    var textColor: String
    var backgroundColor: String
    var selectedTextColor: String?
    var selectedBackgroundColor: String?
    var underlineColor: String?
    var backgroundImage: String?
    var backgroundImageDrawMode: Int?
    var isBackgroundScrollable: Bool?

    var id: String { key }

    static let all: [ReaderTheme] = {
        guard let url = Bundle.main.url(forResource: "reader_themes", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([ReaderTheme].self, from: data) else { return [] }
        return list
    }()

    static let fallback = ReaderTheme(key: "default", title: "Default", textColor: "222222", backgroundColor: "FFFFFF")

    static func theme(for key: String) -> ReaderTheme {
        all.first { $0.key == key } ?? all.first ?? fallback
    }

    var textUIColor: UIColor { UIColor(themeColorString: textColor) }
    var backgroundUIColor: UIColor { UIColor(themeColorString: backgroundColor) }

    var isDark: Bool {
        if let bg = UIColor(hexString: backgroundColor) { return bg.isDarkColor }
        return false
    }
}

extension UIColor {
    /// 支持 hex 与 Readingo 里的系统色名（label / systemBackground 等）
    convenience init(themeColorString string: String) {
        let s = string.trimmingCharacters(in: .whitespacesAndNewlines)
        switch s.lowercased() {
        case "label":
            self.init { $0.userInterfaceStyle == .dark ? .white : .black }
        case "systembackground":
            self.init { $0.userInterfaceStyle == .dark ? UIColor(white: 0.12, alpha: 1) : .white }
        case "secondarylabel":
            self.init { $0.userInterfaceStyle == .dark ? UIColor(white: 0.6, alpha: 1) : UIColor(white: 0.35, alpha: 1) }
        default:
            if let color = UIColor(hexString: s) {
                self.init(cgColor: color.cgColor)
            } else {
                self.init(white: 0.5, alpha: 1)
            }
        }
    }

    convenience init?(hexString: String) {
        var hex = hexString.trimmingCharacters(in: .whitespacesAndNewlines)
        if hex.hasPrefix("#") { hex.removeFirst() }
        guard hex.count == 6, let value = UInt64(hex, radix: 16) else { return nil }
        self.init(red: CGFloat((value >> 16) & 0xFF) / 255,
                  green: CGFloat((value >> 8) & 0xFF) / 255,
                  blue: CGFloat(value & 0xFF) / 255,
                  alpha: 1)
    }

    var isDarkColor: Bool {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return (0.299 * r + 0.587 * g + 0.114 * b) < 0.5
    }
}
