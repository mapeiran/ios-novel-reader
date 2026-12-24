import Foundation

struct EpubChapter {
    var title: String
    var text: String
}

struct EpubBook {
    var title: String
    var author: String?
    var chapters: [EpubChapter]
    var coverData: Data?
}

enum EpubError: LocalizedError {
    case invalid(String)
    case noContent

    var errorDescription: String? {
        switch self {
        case .invalid(let m): return "EPUB 解析失败：\(m)"
        case .noContent: return "EPUB 没有可读的正文"
        }
    }
}

// MARK: - OPF 解析

private final class OPFParserDelegate: NSObject, XMLParserDelegate {
    struct Item {
        var href: String
        var mediaType: String
        var properties: String
    }

    var title = ""
    var creator = ""
    var manifest: [String: Item] = [:]
    var spine: [String] = []
    var coverId: String?
    var ncxId: String?
    var navId: String?

    private var inTitle = false
    private var inCreator = false
    private var buffer = ""

    func parser(_ parser: XMLParser, didStartElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?,
                attributes attributeDict: [String: String] = [:]) {
        switch local(elementName) {
        case "item":
            if let id = attributeDict["id"], let href = attributeDict["href"] {
                let item = Item(href: href,
                                mediaType: attributeDict["media-type"] ?? "",
                                properties: attributeDict["properties"] ?? "")
                manifest[id] = item
                if item.properties.contains("nav") { navId = id }
                if item.mediaType.lowercased().contains("dtbncx") { ncxId = id }
            }
        case "itemref":
            if let idref = attributeDict["idref"] { spine.append(idref) }
        case "meta":
            if attributeDict["name"]?.lowercased() == "cover", let c = attributeDict["content"] {
                coverId = c
            }
        case "title":
            inTitle = true; buffer = ""
        case "creator":
            inCreator = true; buffer = ""
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if inTitle || inCreator { buffer += string }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?) {
        switch local(elementName) {
        case "title":
            if inTitle {
                if title.isEmpty { title = buffer.trimmingCharacters(in: .whitespacesAndNewlines) }
                inTitle = false
            }
        case "creator":
            if inCreator {
                if creator.isEmpty { creator = buffer.trimmingCharacters(in: .whitespacesAndNewlines) }
                inCreator = false
            }
        default:
            break
        }
    }

    private func local(_ s: String) -> String {
        (s.split(separator: ":").last.map(String.init) ?? s).lowercased()
    }
}

// MARK: - EPUB 解析

enum EpubParser {

    static func parse(data: Data) throws -> EpubBook {
        let zip = try ZipReader(data: data)

        guard let containerData = zip.data(for: "META-INF/container.xml") else {
            throw EpubError.invalid("缺少 META-INF/container.xml")
        }
        let container = String(data: containerData, encoding: .utf8) ?? ""
        guard let opfRaw = firstMatch(container, "<rootfile[^>]*full-path=\"([^\"]+)\"") else {
            throw EpubError.invalid("找不到 OPF 路径")
        }
        let opfPath = normalizePath(opfRaw.removingPercentEncoding ?? opfRaw)

        guard let opfData = zip.data(for: opfPath) else {
            throw EpubError.invalid("找不到 OPF 文件：\(opfPath)")
        }

        let delegate = OPFParserDelegate()
        let parser = XMLParser(data: opfData)
        parser.delegate = delegate
        parser.parse()

        let baseDir = dirOf(opfPath)

        // TOC 标题（EPUB2 NCX / EPUB3 nav）
        var titleMap: [String: String] = [:]
        if let ncxId = delegate.ncxId, let item = delegate.manifest[ncxId] {
            let path = resolve(baseDir: baseDir, href: item.href)
            if let d = zip.data(for: path) {
                titleMap.merge(ncxTitles(data: d, baseDir: dirOf(path))) { a, _ in a }
            }
        }
        if let navId = delegate.navId, let item = delegate.manifest[navId] {
            let path = resolve(baseDir: baseDir, href: item.href)
            if let d = zip.data(for: path), let html = decodeHTML(d) {
                for (k, v) in navTitles(html: html, baseDir: dirOf(path)) where titleMap[k] == nil {
                    titleMap[k] = v
                }
            }
        }

        // spine → 章节
        var chapters: [EpubChapter] = []
        for idref in delegate.spine {
            guard let item = delegate.manifest[idref] else { continue }
            let path = resolve(baseDir: baseDir, href: item.href)
            guard let d = zip.data(for: path), let html = decodeHTML(d) else { continue }
            let text = htmlToText(html)
            if text.isEmpty { continue }
            var title = titleMap[path] ?? headingTitle(html) ?? ""
            if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                title = "第 \(chapters.count + 1) 章"
            }
            chapters.append(EpubChapter(title: title, text: text))
        }

        guard !chapters.isEmpty else { throw EpubError.noContent }

        // 封面
        var coverData: Data?
        if let coverId = delegate.coverId, let item = delegate.manifest[coverId] {
            coverData = zip.data(for: resolve(baseDir: baseDir, href: item.href))
        }
        if coverData == nil,
           let item = delegate.manifest.values.first(where: { $0.properties.contains("cover-image") }) {
            coverData = zip.data(for: resolve(baseDir: baseDir, href: item.href))
        }

        return EpubBook(title: delegate.title,
                        author: delegate.creator.isEmpty ? nil : delegate.creator,
                        chapters: chapters,
                        coverData: coverData)
    }

    // MARK: - 路径

    static func normalizePath(_ path: String) -> String {
        var parts: [String] = []
        for comp in path.split(separator: "/") {
            let c = String(comp)
            if c.isEmpty || c == "." { continue }
            if c == ".." { if !parts.isEmpty { parts.removeLast() }; continue }
            parts.append(c)
        }
        return parts.joined(separator: "/")
    }

    static func resolve(baseDir: String, href: String) -> String {
        let noFragment = href.split(separator: "#").first.map(String.init) ?? href
        let decoded = noFragment.removingPercentEncoding ?? noFragment
        let combined = baseDir.isEmpty ? decoded : baseDir + "/" + decoded
        return normalizePath(combined)
    }

    static func dirOf(_ path: String) -> String {
        path.split(separator: "/").dropLast().joined(separator: "/")
    }

    // MARK: - 目录标题

    private static func ncxTitles(data: Data, baseDir: String) -> [String: String] {
        let xml = String(data: data, encoding: .utf8) ?? String(decoding: data, as: UTF8.self)
        let texts = matches(xml, "<navLabel[^>]*>[\\s\\S]*?<text[^>]*>([\\s\\S]*?)</text>")
        let srcs = matches(xml, "<content[^>]*src=\"([^\"]+)\"")
        var map: [String: String] = [:]
        for (i, src) in srcs.enumerated() where i < texts.count {
            map[resolve(baseDir: baseDir, href: src)] = cleanText(texts[i])
        }
        return map
    }

    private static func navTitles(html: String, baseDir: String) -> [String: String] {
        let re = try? NSRegularExpression(pattern: "<a[^>]*href=\"([^\"]+)\"[^>]*>([\\s\\S]*?)</a>", options: [.caseInsensitive])
        guard let re else { return [:] }
        let ns = html as NSString
        var map: [String: String] = [:]
        for m in re.matches(in: html, range: NSRange(location: 0, length: ns.length)) {
            guard m.numberOfRanges >= 3 else { continue }
            let href = ns.substring(with: m.range(at: 1))
            let inner = ns.substring(with: m.range(at: 2))
            let title = cleanText(inner)
            if !title.isEmpty { map[resolve(baseDir: baseDir, href: href)] = title }
        }
        return map
    }

    // MARK: - HTML → 纯文本

    static func decodeHTML(_ data: Data) -> String? {
        if let s = String(data: data, encoding: .utf8) { return s }
        if let s = String(data: data, encoding: .utf16) { return s }
        if let d = EncodingDetector.decodeBest(data) { return d.text }
        return String(data: data, encoding: .isoLatin1)
    }

    static func htmlToText(_ html: String) -> String {
        var s = html
        s = s.replacingOccurrences(of: "(?is)<script.*?</script>", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "(?is)<style.*?</style>", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "(?is)<head\\b[^>]*>.*?</head>", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "(?is)<(nav|aside|footer)\\b[^>]*>.*?</\\1>", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "(?i)<br[^>]*>", with: "\n", options: .regularExpression)
        s = s.replacingOccurrences(of: "(?i)</(p|div|h[1-6]|li|tr|section|article|blockquote)>", with: "\n\n", options: .regularExpression)
        s = s.replacingOccurrences(of: "(?i)<(p|div|h[1-6]|li|tr|section|article|blockquote)[^>]*>", with: "\n", options: .regularExpression)
        s = s.replacingOccurrences(of: "(?is)<[^>]+>", with: "", options: .regularExpression)
        s = decodeEntities(s)
        s = s.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .joined(separator: "\n")
        while s.contains("\n\n\n") {
            s = s.replacingOccurrences(of: "\n\n\n", with: "\n\n")
        }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func headingTitle(_ html: String) -> String? {
        for tag in ["h1", "h2", "h3", "title"] {
            if let raw = firstMatch(html, "<\(tag)[^>]*>([\\s\\S]*?)</\(tag)>") {
                let t = cleanText(raw)
                if !t.isEmpty && t.count <= 60 { return t }
            }
        }
        return nil
    }

    // MARK: - HTML 元数据 / 标题分章

    static func htmlDocumentTitle(_ html: String) -> String? {
        guard let raw = firstMatch(html, "(?is)<title[^>]*>([\\s\\S]*?)</title>") else { return nil }
        let t = cleanText(raw)
        return t.isEmpty ? nil : t
    }

    static func htmlMetaAuthor(_ html: String) -> String? {
        if let m = firstMatch(html, "(?is)(<meta[^>]*name\\s*=\\s*[\"']?author[\"']?[^>]*>)") {
            if let c = firstMatch(m, "(?is)content\\s*=\\s*[\"']([^\"']+)[\"']") { return cleanText(c) }
        }
        if let c = firstMatch(html, "(?is)<meta[^>]*content\\s*=\\s*[\"']([^\"']+)[\"'][^>]*name\\s*=\\s*[\"']?author") { return cleanText(c) }
        return nil
    }

    static func htmlHeadingSections(_ html: String) -> [(title: String, body: String)] {
        var s = html
        s = s.replacingOccurrences(of: "(?is)<script.*?</script>", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "(?is)<style.*?</style>", with: "", options: .regularExpression)
        if let body = firstMatch(s, "(?is)<body[^>]*>([\\s\\S]*)</body>") { s = body }
        guard let re = try? NSRegularExpression(pattern: "(?is)<h[1-3][^>]*>([\\s\\S]*?)</h[1-3]>") else { return [] }
        let ns = s as NSString
        let matches = re.matches(in: s, range: NSRange(location: 0, length: ns.length))
        guard matches.count >= 2 else { return [] }
        var result: [(String, String)] = []
        for (i, m) in matches.enumerated() {
            let heading = cleanText(ns.substring(with: m.range(at: 1)))
            let bStart = m.range.location + m.range.length
            let bEnd = i + 1 < matches.count ? matches[i + 1].range.location : ns.length
            let part = ns.substring(with: NSRange(location: bStart, length: max(0, bEnd - bStart)))
            result.append((heading, htmlToText(part)))
        }
        return result
    }

    // MARK: - 文本工具

    private static func cleanText(_ raw: String) -> String {
        let stripped = raw.replacingOccurrences(of: "(?is)<[^>]+>", with: "", options: .regularExpression)
        return decodeEntities(stripped).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func decodeEntities(_ s: String) -> String {
        var t = s
        let map = ["&nbsp;": " ", "&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": "\"",
                   "&#39;": "'", "&apos;": "'", "&hellip;": "…", "&mdash;": "—",
                   "&ldquo;": "“", "&rdquo;": "”", "&lsquo;": "‘", "&rsquo;": "’"]
        for (k, v) in map { t = t.replacingOccurrences(of: k, with: v) }

        let re = try? NSRegularExpression(pattern: "&#(?:[xX]([0-9A-Fa-f]+)|([0-9]+));")
        guard let re else { return t }
        let ns = NSMutableString(string: t)
        let found = re.matches(in: t, range: NSRange(location: 0, length: ns.length))
        for m in found.reversed() {
            let hex = m.range(at: 1).location != NSNotFound ? ns.substring(with: m.range(at: 1)) : nil
            let num = m.range(at: 2).location != NSNotFound ? ns.substring(with: m.range(at: 2)) : nil
            let value: UInt32? = hex.flatMap { UInt32($0, radix: 16) } ?? num.flatMap { UInt32($0) }
            if let value, let scalar = Unicode.Scalar(value) {
                ns.replaceCharacters(in: m.range, with: String(scalar))
            }
        }
        return ns as String
    }

    private static func firstMatch(_ text: String, _ pattern: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let m = re.firstMatch(in: text, options: [], range: range),
              m.numberOfRanges > 1,
              let r = Range(m.range(at: 1), in: text) else { return nil }
        return String(text[r])
    }

    private static func matches(_ text: String, _ pattern: String) -> [String] {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        return re.matches(in: text, options: [], range: range).compactMap { m in
            guard m.numberOfRanges > 1, let r = Range(m.range(at: 1), in: text) else { return nil }
            return String(text[r])
        }
    }
}