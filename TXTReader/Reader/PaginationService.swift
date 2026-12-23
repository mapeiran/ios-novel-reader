import UIKit
import CoreText

/// 基于 CoreText 的分页
enum PaginationService {
    static func paginate(attributed: NSAttributedString, in rect: CGRect) -> [NSRange] {
        guard attributed.length > 0, rect.width > 0, rect.height > 0 else { return [] }
        var ranges: [NSRange] = []
        let framesetter = CTFramesetterCreateWithAttributedString(attributed)
        let path = CGPath(rect: rect, transform: nil)
        var offset = 0
        let total = attributed.length
        while offset < total {
            let frame = CTFramesetterCreateFrame(framesetter, CFRangeMake(offset, 0), path, nil)
            let visible = CTFrameGetVisibleStringRange(frame)
            if visible.length == 0 { break }
            ranges.append(NSRange(location: offset, length: visible.length))
            offset += visible.length
        }
        return ranges
    }

    static func textHeight(attributed: NSAttributedString, width: CGFloat) -> CGFloat {
        guard attributed.length > 0, width > 0 else { return 0 }
        let framesetter = CTFramesetterCreateWithAttributedString(attributed)
        let size = CTFramesetterSuggestFrameSizeWithConstraints(
            framesetter, CFRangeMake(0, 0), nil,
            CGSize(width: width, height: .greatestFiniteMagnitude), nil)
        return ceil(size.height)
    }

    static func lineCount(attributed: NSAttributedString, rect: CGRect) -> Int {
        let framesetter = CTFramesetterCreateWithAttributedString(attributed)
        let path = CGPath(rect: CGRect(origin: .zero, size: rect.size), transform: nil)
        let frame = CTFramesetterCreateFrame(framesetter, CFRangeMake(0, 0), path, nil)
        return (CTFrameGetLines(frame) as? [CTLine] ?? []).count
    }

    /// 分页底部对齐：把页底剩余空间均摊到行间距
    static func bottomAligned(_ content: NSAttributedString, rect: CGRect, leftover: CGFloat) -> NSAttributedString {
        let lines = lineCount(attributed: content, rect: rect)
        guard lines > 1, leftover > 0 else { return content }
        let m = NSMutableAttributedString(attributedString: content)
        let extra = leftover / CGFloat(lines - 1)
        m.enumerateAttribute(.paragraphStyle, in: NSRange(location: 0, length: m.length), options: []) { value, range, _ in
            guard let style = value as? NSParagraphStyle,
                  let copy = style.mutableCopy() as? NSMutableParagraphStyle else { return }
            copy.lineSpacing += extra
            m.addAttribute(.paragraphStyle, value: copy, range: range)
        }
        return m
    }

    static func pageIndex(for offset: Int, in pages: [NSRange]) -> Int {
        pages.firstIndex { offset < $0.location + $0.length } ?? 0
    }
}
