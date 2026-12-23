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
        paragraph.alignment = .justified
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
        return NSAttributedString(string: source, attributes: attributes)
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
