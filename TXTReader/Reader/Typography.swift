import UIKit

/// 排版参数 → 富文本
struct Typography {
    var fontName: String = ""
    var fontSize: CGFloat = 18
    var lineSpacing: CGFloat = 6
    var paragraphSpacing: CGFloat = 12
    var letterSpacing: CGFloat = 0
    var firstLineIndent: Bool = true
    var textColor: UIColor = .black
    var simplified: Bool = true
    var bionic: Bool = false
    var alignment: NSTextAlignment = .justified
    var bottomAligned: Bool = false
    var chapterTitleShow: Bool = true
    var chapterTitleSeparate: Bool = false
    var chapterTitleSize: CGFloat = 30
    var chapterTitleSpacing: CGFloat = 25
    var chapterTitleAlign: NSTextAlignment = .center
    var chapterTitleHighlight: Bool = false

    func applyingChapterTitle(to attr: NSAttributedString, title: String) -> NSAttributedString {
        guard !title.isEmpty else { return attr }
        let m = NSMutableAttributedString(attributedString: attr)
        let ns = m.string as NSString
        let searchLen = min(ns.length, 80)
        let r = ns.range(of: title, options: [], range: NSRange(location: 0, length: searchLen))
        guard r.location != NSNotFound else { return attr }
        if !chapterTitleShow {
            m.addAttribute(.foregroundColor, value: UIColor.clear, range: r)
            return m
        }
        if chapterTitleSeparate {
            let ps = NSMutableParagraphStyle()
            ps.alignment = chapterTitleAlign
            ps.paragraphSpacing = chapterTitleSpacing
            m.addAttributes([.font: UIFont.systemFont(ofSize: chapterTitleSize, weight: .bold), .paragraphStyle: ps], range: r)
        }
        if chapterTitleHighlight {
            m.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: r)
        }
        return m
    }

    func attributedString(for text: String) -> NSAttributedString {
        let source = simplified ? EncodingDetector.toSimplified(text) : text
        let font: UIFont
        if !fontName.isEmpty, let custom = UIFont(name: fontName, size: fontSize) {
            font = custom
        } else {
            font = UIFont.systemFont(ofSize: fontSize)
        }
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = lineSpacing
        paragraph.paragraphSpacing = paragraphSpacing
        paragraph.lineBreakMode = .byCharWrapping
        paragraph.alignment = alignment
        if firstLineIndent {
            paragraph.firstLineHeadIndent = fontSize * 2
            paragraph.headIndent = 0
        }
        var attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .paragraphStyle: paragraph,
            .foregroundColor: textColor
        ]
        if letterSpacing != 0 { attributes[.kern] = letterSpacing }
        let result = NSMutableAttributedString(string: source, attributes: attributes)
        if bionic { Self.applyBionic(to: result, font: font) }
        return result
    }

    /// 仿生阅读：拉丁单词加粗前半；中文每 2 字加粗第 1 字
    private static func applyBionic(to string: NSMutableAttributedString, font: UIFont) {
        let boldFont: UIFont
        if let desc = font.fontDescriptor.withSymbolicTraits(.traitBold) {
            boldFont = UIFont(descriptor: desc, size: font.pointSize)
        } else {
            boldFont = font
        }
        let ns = string.string as NSString
        let length = ns.length
        var i = 0
        while i < length {
            let c = ns.character(at: i)
            if isAlnum(c) {
                var j = i
                while j < length, isAlnum(ns.character(at: j)) { j += 1 }
                let boldLen = max(1, (j - i) / 2)
                string.addAttribute(.font, value: boldFont, range: NSRange(location: i, length: boldLen))
                i = j
            } else if isCJK(c) {
                var j = i
                while j < length, isCJK(ns.character(at: j)) { j += 1 }
                var k = i
                while k < j {
                    string.addAttribute(.font, value: boldFont, range: NSRange(location: k, length: 1))
                    k += 2
                }
                i = j
            } else {
                i += 1
            }
        }
    }

    private static func isAlnum(_ c: unichar) -> Bool {
        (c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122)
    }

    private static func isCJK(_ c: unichar) -> Bool {
        c >= 0x4E00 && c <= 0x9FFF
    }
}

/// 阅读区（屏幕安全区 + 上下留白）
enum ReaderLayout {
    static func readRect(in bounds: CGRect, safeTop: CGFloat, safeBottom: CGFloat, margin: CGFloat = 16) -> CGRect {
        let top = safeTop + 40
        let bottom = safeBottom + 48
        return CGRect(x: margin, y: top,
                      width: max(0, bounds.width - margin * 2),
                      height: max(0, bounds.height - top - bottom))
    }
}
