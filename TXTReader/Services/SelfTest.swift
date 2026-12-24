import Foundation
import UIKit

/// 全量自测：用临时目录隔离，不碰用户真实数据
enum SelfTest {
    static var passed = 0
    static var failed = 0

    private static func check(_ name: String, _ ok: Bool) {
        if ok { passed += 1; print("SELFTEST PASS \(name)") }
        else { failed += 1; print("SELFTEST FAIL \(name)") }
    }

    static func runAll() {
        passed = 0; failed = 0
        print("SELFTEST START")
        testEncoding()
        testChapterParser()
        testFormats()
        testHTML()
        testImportFlow()
        testLibraryStore()
        testCodable()
        testResources()
        testSpeechChunks()
        testSettingsSanity()
        print("SELFTEST RESULT passed=\(passed) failed=\(failed)")
    }

    private static func testEncoding() {
        let utf = Data("你好，世界".utf8)
        check("encoding.utf8", EncodingDetector.decodeBest(utf)?.text == "你好，世界")
        let gbk = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)))
        if let d = "中文测试".data(using: gbk) {
            check("encoding.gbk", EncodingDetector.decodeBest(d)?.text == "中文测试")
        } else {
            check("encoding.gbk", false)
        }
        check("encoding.normalize", EncodingDetector.normalize("a\r\nb\rc") == "a\nb\nc")
    }

    private static func testChapterParser() {
        let txt = "第一章 开端\n\n这是正文。\n\n第二章 继续\n\n更多正文。"
        let cs = ChapterParser.parse(text: txt)
        check("chapter.count", cs.count == 2)
        check("chapter.title", cs.first?.title.contains("第一章") == true)
        let whole = ChapterParser.parse(text: "没有章节标记的一整段文字。")
        check("chapter.fallback", whole.count == 1 && whole[0].title == "全文")
        check("chapter.rules", !ChapterRule.enabledRules.isEmpty)
    }

    private static func testFormats() {
        let md = "# 第一章 起点\n\n**加粗** [链接](http://x) `code`\n\n# 第二章\n\n正文。"
        let secs = ExtraFormatParsers.markdownSections(md)
        check("md.sections", secs.count == 2)
        check("md.title", secs.first?.0 == "第一章 起点")
        check("md.inline", !secs[0].1.contains("**") && !secs[0].1.contains("http"))
        let fb2 = "<FictionBook><body><section><title><p>第一卷</p></title><p>你好世界&amp;再见。</p></section></body></FictionBook>"
        let fb2t = ExtraFormatParsers.fb2Text(fb2)
        check("fb2.text", fb2t.contains("你好世界") && fb2t.contains("第一卷"))
        let rtf = "{\\rtf1\\ansi \\b Hello RTF\\b0 \\par Second line}"
        if let d = rtf.data(using: .utf8), let t = ExtraFormatParsers.rtfText(data: d) {
            check("rtf.text", t.contains("Hello RTF") && t.contains("Second line"))
        } else { check("rtf.text", false) }
    }

    private static func testHTML() {
        let html = "<html><head><title>HTML书名</title><meta name=\"author\" content=\"张三\"></head><body><h1>第一章 开始</h1><p>内容一</p><h2>第二章 继续</h2><p>内容二</p><script>var a=1</script></body></html>"
        check("html.title", EpubParser.htmlDocumentTitle(html) == "HTML书名")
        check("html.author", EpubParser.htmlMetaAuthor(html) == "张三")
        check("html.sections", EpubParser.htmlHeadingSections(html).count == 2)
        let plain = EpubParser.htmlToText(html)
        check("html.plain", plain.contains("内容一") && !plain.contains("var a"))
    }

    private static func testImportFlow() {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("selftest-" + UUID().uuidString, isDirectory: true)
        try? fm.createDirectory(at: root, withIntermediateDirectories: true)
        let storage = Storage(root: root)
        defer { try? fm.removeItem(at: root) }

        let txtURL = root.appendingPathComponent("测试书.txt")
        let txt = "第一章 开始\n\n内容。\n\n第二章 结束\n\n内容2"
        try? txt.write(to: txtURL, atomically: true, encoding: .utf8)
        if let (book, chapters) = try? BookImportService.importTXTSync(from: txtURL, storage: storage) {
            check("import.txt", book.chapterCount == 2 && chapters.count == 2 && fm.fileExists(atPath: book.filePath))
            check("import.txt.chars", book.totalChars == (txt as NSString).length)
        } else { check("import.txt", false) }

        let htmlURL = root.appendingPathComponent("网页.html")
        let html = "<html><head><title>HTML书名</title><meta name=\"author\" content=\"张三\"></head><body><h1>第一章 开始</h1><p>内容一</p><h2>第二章 继续</h2><p>内容二</p></body></html>"
        try? html.write(to: htmlURL, atomically: true, encoding: .utf8)
        if let (book, chapters) = try? BookImportService.importHTMLSync(from: htmlURL, storage: storage) {
            check("import.html", book.title == "HTML书名" && book.author == "张三" && chapters.count == 2)
        } else { check("import.html", false) }

        let md = "# 第一章 起点\n\n内容。\n\n# 第二章\n\n内容2"
        let mdURL = root.appendingPathComponent("markdown书.md")
        try? md.write(to: mdURL, atomically: true, encoding: .utf8)
        if let (_, chapters) = try? BookImportService.importMarkdownSync(from: mdURL, storage: storage) {
            check("import.md", chapters.count == 2)
        } else { check("import.md", false) }

        let rtfURL = root.appendingPathComponent("rtf书.rtf")
        let rtf = "{\\rtf1\\ansi \\b Hello RTF\\b0 \\par Second line}"
        try? rtf.data(using: .utf8)?.write(to: rtfURL)
        if let (book, chapters) = try? BookImportService.importRTFSync(from: rtfURL, storage: storage) {
            check("import.rtf", chapters.count >= 1 && book.totalChars > 0)
        } else { check("import.rtf", false) }

        let fb2 = "<FictionBook><body><section><title><p>第一卷</p></title><p>你好世界&amp;再见。</p></section></body></FictionBook>"
        let fb2URL = root.appendingPathComponent("fb2书.fb2")
        try? fb2.write(to: fb2URL, atomically: true, encoding: .utf8)
        if let (book, _) = try? BookImportService.importFB2Sync(from: fb2URL, storage: storage) {
            check("import.fb2", book.totalChars > 0)
        } else { check("import.fb2", false) }
    }

    private static func testLibraryStore() {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("selftest-lib-" + UUID().uuidString, isDirectory: true)
        try? fm.createDirectory(at: root, withIntermediateDirectories: true)
        let storage = Storage(root: root)
        defer { try? fm.removeItem(at: root) }

        let lib = LibraryStore(storage: storage)
        let id = UUID()
        var b = Book(title: "测试书", filePath: storage.bookFileURL(for: id).path)
        b.id = id
        lib.add(b, chapters: [Chapter(index: 0, title: "第一章", start: 0, end: 50)])
        check("lib.add", lib.books.count == 1)
        check("lib.chapters", lib.chapters(for: b).count == 1)

        lib.toggleFavorite(lib.books[0])
        check("lib.favorite", lib.books[0].isFavorite)

        lib.setStatus(lib.books[0], .finished)
        check("lib.status", lib.books[0].status == .finished)

        let rec = ReadingRecord(bookId: id, chapterIndex: 0, pageIndex: 0, charOffset: 0, percent: 0.5)
        lib.saveProgress(rec)
        check("lib.progress", abs(lib.books[0].progress - 0.5) < 0.001)
        check("lib.record", lib.record(for: b)?.percent == 0.5)

        var bb = lib.books[0]
        bb.tags = ["标签A"]
        lib.update(bb)
        check("lib.tags", lib.allTags.contains("标签A"))

        lib.delete(lib.books[0])
        check("lib.delete", lib.books.isEmpty && lib.trash.count == 1)
        lib.restore(lib.trash[0])
        check("lib.restore", lib.books.count == 1 && lib.trash.isEmpty)
        lib.delete(lib.books[0])
        lib.permanentlyDelete(lib.trash[0])
        check("lib.permanent", lib.trash.isEmpty)
    }

    private static func testCodable() {
        let json = "{\"daily\":{\"2026-12-24\":{\"seconds\":1,\"pages\":2,\"words\":3}},\"totalSeconds\":1,\"totalPages\":2,\"openedBookIDs\":[\"x\"],\"dailyBookIDs\":{\"2026-12-24\":[\"x\"]}}".data(using: .utf8)!
        let st = try? JSONDecoder().decode(ReadingStats.self, from: json)
        check("stats.decode", st?.daily["2026-12-24"]?.words == 3 && st?.dailyBookIDs?["2026-12-24"] == ["x"])
        let old = "{\"daily\":{},\"totalSeconds\":0,\"totalPages\":0,\"openedBookIDs\":[]}".data(using: .utf8)!
        check("stats.backward", (try? JSONDecoder().decode(ReadingStats.self, from: old)) != nil)

        var book = Book(title: "x", filePath: "/tmp/x")
        book.summary = "简介"
        if let d = try? JSONEncoder().encode(book), let back = try? JSONDecoder().decode(Book.self, from: d) {
            check("book.codable", back.summary == "简介" && back.title == "x")
        } else { check("book.codable", false) }
    }

    private static func testResources() {
        let covers = (1...10).filter { Bundle.main.path(forResource: "cover_default_\($0)", ofType: "png") != nil }.count
        check("res.covers", covers == 10)
        check("res.appThemes", AppTheme.all.count >= 7)
        check("res.readerThemes", ReaderTheme.all.count >= 20)
        check("res.themeFallback", ReaderThemeStore.shared.theme(for: "no-such-key").key.count > 0)
    }

    private static func testSpeechChunks() {
        let long = String(repeating: "你好。", count: 300)
        let ch = SpeechService.chunks(of: long)
        check("speech.chunks", ch.count > 1 && ch.allSatisfy { $0.count <= 810 })
        check("speech.chunksJoin", ch.joined() == long)
        check("speech.filterReplace", TTSTextFilter.apply("婷婷说你听听", replacements: "婷婷=听听", specialChars: "") == "听听说你听听")
        check("speech.filterChars", TTSTextFilter.apply("正文【求票】继续", replacements: "", specialChars: "【求票】") == "正文继续")
        check("speech.filterEmpty", TTSTextFilter.apply("【求票】", replacements: "", specialChars: "【求票】").isEmpty)
    }

    private static func testSettingsSanity() {
        let s = ReaderSettings.shared
        check("settings.fontSize", s.fontSize >= 10 && s.fontSize <= 40)
        check("settings.ttsProvider", ["系统语音", "Azure 语音", "OpenAI 语音"].contains(s.ttsProvider))
        check("settings.layoutColumns", (2...6).contains(s.shelfGridColumns))
        check("settings.alignment", ["居中", "左对齐", "右对齐"].contains(s.chapterTitleAlignment))
    }
}