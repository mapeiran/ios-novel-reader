import Foundation

struct OPDSLink: Hashable {
    let rel: String
    let href: String
    let type: String
}

struct OPDSEntry: Identifiable, Hashable {
    let title: String
    let author: String?
    let summary: String?
    let links: [OPDSLink]

    var id: String { title + "|" + links.map(\.href).joined(separator: ",") }

    var acquisitionLink: OPDSLink? {
        if let l = links.first(where: { $0.rel.contains("acquisition") }) { return l }
        return links.first { $0.type.contains("epub") || $0.type.contains("plain") || $0.type.contains("html") }
    }

    var navigationLink: OPDSLink? {
        links.first { $0.rel == "subsection" || $0.type.contains("atom+xml") }
    }
}

struct OPDSFeed {
    let title: String
    let entries: [OPDSEntry]
    let links: [OPDSLink]
}

enum OPDSError: LocalizedError {
    case badResponse

    var errorDescription: String? { "OPDS 返回异常" }
}

/// OPDS (Atom) 目录解析
enum OPDSClient {
    static func fetch(_ url: URL) async throws -> OPDSFeed {
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw OPDSError.badResponse
        }
        return parse(data, baseURL: url)
    }

    static func parse(_ data: Data, baseURL: URL) -> OPDSFeed {
        let delegate = OPDSXMLDelegate(baseURL: baseURL)
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return OPDSFeed(title: delegate.feedTitle.isEmpty ? "OPDS" : delegate.feedTitle,
                        entries: delegate.entries,
                        links: delegate.feedLinks)
    }
}

private final class OPDSXMLDelegate: NSObject, XMLParserDelegate {
    let baseURL: URL
    var feedTitle = ""
    var feedLinks: [OPDSLink] = []
    var entries: [OPDSEntry] = []

    private var inEntry = false
    private var curTitle = ""
    private var curAuthor = ""
    private var curSummary = ""
    private var curLinks: [OPDSLink] = []
    private var text = ""

    init(baseURL: URL) { self.baseURL = baseURL }

    private func local(_ s: String) -> String {
        (s.split(separator: ":").last.map(String.init) ?? s).lowercased()
    }

    private func absolute(_ href: String) -> String {
        let trimmed = href.trimmingCharacters(in: .whitespacesAndNewlines)
        if let u = URL(string: trimmed, relativeTo: baseURL)?.absoluteURL { return u.absoluteString }
        return trimmed
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?,
                attributes attributeDict: [String: String] = [:]) {
        let n = local(elementName)
        text = ""
        switch n {
        case "entry":
            inEntry = true
            curTitle = ""; curAuthor = ""; curSummary = ""; curLinks = []
        case "link":
            let link = OPDSLink(rel: attributeDict["rel"] ?? "",
                                href: absolute(attributeDict["href"] ?? ""),
                                type: attributeDict["type"] ?? "")
            if inEntry { curLinks.append(link) } else { feedLinks.append(link) }
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

    func parser(_ parser: XMLParser, didEndElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?) {
        let n = local(elementName)
        switch n {
        case "title":
            if inEntry { curTitle = text.trimmingCharacters(in: .whitespacesAndNewlines) }
            else if feedTitle.isEmpty { feedTitle = text.trimmingCharacters(in: .whitespacesAndNewlines) }
        case "name":
            if inEntry && curAuthor.isEmpty { curAuthor = text.trimmingCharacters(in: .whitespacesAndNewlines) }
        case "summary":
            if inEntry { curSummary = text.trimmingCharacters(in: .whitespacesAndNewlines) }
        case "entry":
            entries.append(OPDSEntry(title: curTitle.isEmpty ? "未命名" : curTitle,
                                     author: curAuthor.isEmpty ? nil : curAuthor,
                                     summary: curSummary.isEmpty ? nil : curSummary,
                                     links: curLinks))
            inEntry = false
        default:
            break
        }
    }
}
