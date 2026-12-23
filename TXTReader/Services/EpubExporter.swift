import Foundation

/// TXT → EPUB 导出（按现有章节生成 EPUB2）
enum EpubExporter {
    private static func esc(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }

    static func makeEpub(book: Book, chapters: [Chapter], text: String) -> Data {
        let ns = text as NSString
        var chapterDocs: [(title: String, body: String)] = []

        for (i, ch) in chapters.enumerated() {
            let start = min(max(0, ch.start), ns.length)
            let end = min(max(start, ch.end), ns.length)
            let raw = ns.substring(with: NSRange(location: start, length: end - start))
            var lines = raw.components(separatedBy: "\n")
            let title = ch.title.isEmpty ? "第 \(i + 1) 章" : ch.title
            if let first = lines.first, first.trimmingCharacters(in: .whitespaces) == title {
                lines.removeFirst()
            }
            let paras = lines.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            let body = paras.map { "<p>\(esc($0))</p>" }.joined(separator: "\n")
            chapterDocs.append((title, body))
        }

        let uid = "urn:uuid:\(book.id.uuidString)"
        var entries: [(name: String, data: Data)] = []
        entries.append(("mimetype", Data("application/epub+zip".utf8)))

        let container = """
        <?xml version="1.0" encoding="UTF-8"?>
        <container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
          <rootfiles>
            <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
          </rootfiles>
        </container>
        """
        entries.append(("META-INF/container.xml", Data(container.utf8)))

        var manifest = ""
        var spine = ""
        var navPoints = ""
        for (i, doc) in chapterDocs.enumerated() {
            let file = "chapter_\(i).xhtml"
            let xhtml = """
            <?xml version="1.0" encoding="utf-8"?>
            <!DOCTYPE html>
            <html xmlns="http://www.w3.org/1999/xhtml" xml:lang="zh">
            <head><meta charset="utf-8"/><title>\(esc(doc.title))</title></head>
            <body>
            <h1>\(esc(doc.title))</h1>
            \(doc.body)
            </body>
            </html>
            """
            entries.append(("OEBPS/\(file)", Data(xhtml.utf8)))
            manifest += "    <item id=\"ch\(i)\" href=\"\(file)\" media-type=\"application/xhtml+xml\"/>\n"
            spine += "    <itemref idref=\"ch\(i)\"/>\n"
            navPoints += "    <navPoint id=\"np\(i)\" playOrder=\"\(i + 1)\"><navLabel><text>\(esc(doc.title))</text></navLabel><content src=\"\(file)\"/></navPoint>\n"
        }

        let opf = """
        <?xml version="1.0" encoding="utf-8"?>
        <package xmlns="http://www.idpf.org/2007/opf" version="2.0" unique-identifier="book-id">
          <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
            <dc:title>\(esc(book.title))</dc:title>
            <dc:creator>\(esc(book.author ?? ""))</dc:creator>
            <dc:language>zh</dc:language>
            <dc:identifier id="book-id">\(uid)</dc:identifier>
          </metadata>
          <manifest>
            <item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>
        \(manifest)  </manifest>
          <spine toc="ncx">
        \(spine)  </spine>
        </package>
        """
        entries.append(("OEBPS/content.opf", Data(opf.utf8)))

        let ncx = """
        <?xml version="1.0" encoding="utf-8"?>
        <ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">
          <head><meta name="dtb:uid" content="\(uid)"/></head>
          <docTitle><text>\(esc(book.title))</text></docTitle>
          <navMap>
        \(navPoints)  </navMap>
        </ncx>
        """
        entries.append(("OEBPS/toc.ncx", Data(ncx.utf8)))

        return ZipWriter.build(entries: entries)
    }
}
