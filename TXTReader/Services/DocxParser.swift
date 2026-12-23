import Foundation

enum DocxError: LocalizedError {
    case invalid(String)

    var errorDescription: String? {
        switch self {
        case .invalid(let msg): return "DOCX 解析失败：\(msg)"
        }
    }
}

final class DocxXMLDelegate: NSObject, XMLParserDelegate {
    var paragraphs: [String] = []
    private var current = ""
    private var inText = false

    private func local(_ s: String) -> String {
        (s.split(separator: ":").last.map(String.init) ?? s).lowercased()
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?,
                attributes attributeDict: [String: String] = [:]) {
        switch local(elementName) {
        case "p": current = ""
        case "t": inText = true
        case "br": current += "\n"
        case "tab": current += "\t"
        default: break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if inText { current += string }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?) {
        switch local(elementName) {
        case "t":
            inText = false
        case "p":
            let t = current.trimmingCharacters(in: .whitespacesAndNewlines)
            if !t.isEmpty { paragraphs.append(t) }
        default:
            break
        }
    }
}

/// DOCX 读取：读 zip 中的 word/document.xml，取段落文本；core.xml 取标题/作者
enum DocxParser {
    static func parse(data: Data) throws -> (title: String?, author: String?, text: String) {
        let zip = try ZipReader(data: data)
        guard let doc = zip.data(for: "word/document.xml") else {
            throw DocxError.invalid("不是有效的 DOCX（缺少 word/document.xml）")
        }

        let delegate = DocxXMLDelegate()
        let parser = XMLParser(data: doc)
        parser.delegate = delegate
        guard parser.parse() else {
            throw DocxError.invalid("document.xml 解析失败")
        }

        let text = delegate.paragraphs.joined(separator: "\n\n")
        guard !text.isEmpty else { throw DocxError.invalid("没有读到正文") }

        var title: String?
        var author: String?
        if let core = zip.data(for: "docProps/core.xml") {
            let xml = String(data: core, encoding: .utf8) ?? String(decoding: core, as: UTF8.self)
            title = firstMatch(xml, "<dc:title[^>]*>([\\s\\S]*?)</dc:title>")
            author = firstMatch(xml, "<dc:creator[^>]*>([\\s\\S]*?)</dc:creator>")
        }

        return (title?.isEmpty == true ? nil : title, author?.isEmpty == true ? nil : author, text)
    }

    private static func firstMatch(_ text: String, _ pattern: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let m = re.firstMatch(in: text, options: [], range: range),
              m.numberOfRanges > 1, let r = Range(m.range(at: 1), in: text) else { return nil }
        return String(text[r]).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
