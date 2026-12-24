import UIKit

final class ReaderViewModel {
    let book: Book
    let chapters: [Chapter]
    var typography: Typography
    var readRect: CGRect = .zero

    private var textCache: String?
    private var pageCache: [Int: [PageModel]] = [:]

    init(book: Book, chapters: [Chapter], typography: Typography) {
        self.book = book
        self.chapters = chapters
        self.typography = typography
    }

    func fullText() -> String {
        if let textCache { return textCache }
        let text = (try? String(contentsOfFile: book.filePath, encoding: .utf8)) ?? ""
        textCache = text
        return text
    }

    func chapterText(at index: Int) -> String {
        guard chapters.indices.contains(index) else { return "" }
        let chapter = chapters[index]
        let ns = fullText() as NSString
        let start = min(max(0, chapter.start), ns.length)
        let end = min(max(start, chapter.end), ns.length)
        return ns.substring(with: NSRange(location: start, length: end - start))
    }

    func buildPages(forChapter index: Int) -> [PageModel] {
        if let cached = pageCache[index] { return cached }
        guard readRect.width > 0, readRect.height > 0 else { return [] }
        let text = chapterText(at: index)
        let attributed0 = typography.attributedString(for: text)
        let attributed = chapters.indices.contains(index) ? typography.applyingChapterTitle(to: attributed0, title: chapters[index].title) : attributed0
        let ranges = PaginationService.paginate(attributed: attributed, in: readRect)
        let pages = ranges.enumerated().map { i, range -> PageModel in
            var sub = attributed.attributedSubstring(from: range)
            let h = PaginationService.textHeight(attributed: sub, width: readRect.width)
            var height = h
            if typography.bottomAligned, i < ranges.count - 1 {
                let leftover = readRect.height - h
                if leftover > 0 {
                    sub = PaginationService.bottomAligned(sub, rect: readRect, leftover: leftover)
                    height = readRect.height
                }
            }
            return PageModel(chapterIndex: index, pageIndex: i, totalPages: ranges.count,
                             range: range, content: sub, textHeight: height)
        }
        pageCache[index] = pages
        return pages
    }

    func invalidatePagination() { pageCache.removeAll() }

    func pageIndex(forCharOffset offset: Int, chapterIndex: Int) -> Int {
        let pages = buildPages(forChapter: chapterIndex)
        let localOffset = max(0, offset - chapters[chapterIndex].start)
        return PaginationService.pageIndex(for: localOffset, in: pages.map(\.range))
    }

    func chapterIndex(forCharOffset offset: Int) -> Int {
        guard !chapters.isEmpty else { return 0 }
        var result = 0
        for (i, chapter) in chapters.enumerated() {
            if offset >= chapter.start { result = i } else { break }
        }
        return result
    }

    func makeRecord(chapterIndex: Int, pageIndex: Int) -> ReadingRecord {
        let pages = buildPages(forChapter: chapterIndex)
        let chapter = chapters[chapterIndex]
        let pageRange = pages.indices.contains(pageIndex) ? pages[pageIndex].range : NSRange(location: 0, length: 0)
        let charOffset = chapter.start + pageRange.location
        let total = max(1, (fullText() as NSString).length)
        let percent = min(1.0, Double(charOffset) / Double(total))
        return ReadingRecord(bookId: book.id, chapterIndex: chapterIndex, pageIndex: pageIndex,
                             charOffset: charOffset, percent: percent)
    }
}
