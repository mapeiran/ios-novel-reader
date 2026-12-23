import Foundation

struct WebDAVItem: Identifiable, Hashable {
    let href: String
    let name: String
    let isDirectory: Bool
    let size: Int64?
    var id: String { href }
}

enum WebDAVError: LocalizedError {
    case badURL
    case http(Int)
    case noResponse

    var errorDescription: String? {
        switch self {
        case .badURL: return "服务器地址无效"
        case .http(let code): return "服务器返回 \(code)"
        case .noResponse: return "没有收到响应"
        }
    }
}

/// WebDAV 客户端：PROPFIND 列目录 + Basic auth + GET 下载
final class WebDAVClient {
    let baseURL: URL
    let username: String
    let password: String

    init?(urlString: String, username: String, password: String) {
        var s = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return nil }
        if !s.lowercased().hasPrefix("http") { s = "http://" + s }
        if !s.hasSuffix("/") { s += "/" }
        guard let u = URL(string: s) else { return nil }
        self.baseURL = u
        self.username = username
        self.password = password
    }

    private func makeRequest(method: String, url: URL, depth: String? = nil) -> URLRequest {
        var req = URLRequest(url: url)
        req.httpMethod = method
        if let depth { req.setValue(depth, forHTTPHeaderField: "Depth") }
        req.setValue("application/xml; charset=utf-8", forHTTPHeaderField: "Content-Type")
        let token = Data("\(username):\(password)".utf8).base64EncodedString()
        req.setValue("Basic \(token)", forHTTPHeaderField: "Authorization")
        req.timeoutInterval = 30
        return req
    }

    private func absoluteURL(for href: String) -> URL? {
        if let u = URL(string: href), u.scheme != nil { return u }
        return URL(string: href, relativeTo: baseURL)?.absoluteURL
    }

    func list(path: String) async throws -> [WebDAVItem] {
        let target = path.isEmpty ? baseURL : (absoluteURL(for: path) ?? baseURL)
        let (data, response) = try await URLSession.shared.data(
            for: makeRequest(method: "PROPFIND", url: target, depth: "1"))
        guard let http = response as? HTTPURLResponse else { throw WebDAVError.noResponse }
        guard (200..<300).contains(http.statusCode) else { throw WebDAVError.http(http.statusCode) }

        let all = Self.parseMultiStatus(data)
        let targetPath = (target.path.removingPercentEncoding ?? target.path)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return all.filter { item in
            let p = (absoluteURL(for: item.href)?.path ?? item.href).removingPercentEncoding ?? item.href
            return p.trimmingCharacters(in: CharacterSet(charactersIn: "/")) != targetPath
        }
    }

    func download(href: String) async throws -> Data {
        guard let u = absoluteURL(for: href) else { throw WebDAVError.badURL }
        let (data, response) = try await URLSession.shared.data(for: makeRequest(method: "GET", url: u))
        guard let http = response as? HTTPURLResponse else { throw WebDAVError.noResponse }
        guard (200..<300).contains(http.statusCode) else { throw WebDAVError.http(http.statusCode) }
        return data
    }

    private static func parseMultiStatus(_ data: Data) -> [WebDAVItem] {
        let delegate = WebDAVMultiStatusDelegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return delegate.items
    }
}

private final class WebDAVMultiStatusDelegate: NSObject, XMLParserDelegate {
    var items: [WebDAVItem] = []
    private var inResponse = false
    private var href = ""
    private var displayName = ""
    private var size: Int64?
    private var isDirectory = false
    private var text = ""

    private func local(_ s: String) -> String {
        (s.split(separator: ":").last.map(String.init) ?? s).lowercased()
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?,
                attributes attributeDict: [String: String] = [:]) {
        let n = local(elementName)
        text = ""
        switch n {
        case "response":
            inResponse = true
            href = ""; displayName = ""; size = nil; isDirectory = false
        case "collection":
            if inResponse { isDirectory = true }
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

    func parser(_ parser: XMLParser, didEndElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?) {
        let n = local(elementName)
        guard inResponse else { return }
        switch n {
        case "href":
            if href.isEmpty { href = text.trimmingCharacters(in: .whitespacesAndNewlines) }
        case "displayname":
            displayName = text.trimmingCharacters(in: .whitespacesAndNewlines)
        case "getcontentlength":
            size = Int64(text.trimmingCharacters(in: .whitespacesAndNewlines))
        case "response":
            if !href.isEmpty {
                let name = displayName.isEmpty ? (href as NSString).lastPathComponent : displayName
                items.append(WebDAVItem(href: href, name: name, isDirectory: isDirectory, size: size))
            }
            inResponse = false
        default:
            break
        }
    }
}
