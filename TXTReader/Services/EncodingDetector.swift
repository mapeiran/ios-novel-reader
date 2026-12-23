import Foundation

/// 编码识别：UTF-8(BOM) → UTF-8 → GB18030 → Big5
enum EncodingDetector {
    static let gb18030: String.Encoding = String.Encoding(
        rawValue: CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)))
    static let big5: String.Encoding = String.Encoding(
        rawValue: CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.big5.rawValue)))

    static func decodeBest(_ data: Data) -> (text: String, encoding: String)? {
        if data.starts(with: [0xEF, 0xBB, 0xBF]),
           let s = String(data: data.dropFirst(3), encoding: .utf8) {
            return (normalize(s), "UTF-8")
        }
        if let s = String(data: data, encoding: .utf8) { return (normalize(s), "UTF-8") }
        if let s = String(data: data, encoding: gb18030) { return (normalize(s), "GB18030") }
        if let s = String(data: data, encoding: big5) { return (normalize(s), "Big5") }
        return nil
    }

    static func normalize(_ text: String) -> String {
        var t = text.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        if t.hasPrefix("\u{FEFF}") { t.removeFirst() }
        return t
    }

    /// 繁体 → 简体
    static func toSimplified(_ text: String) -> String {
        let mutable = NSMutableString(string: text)
        CFStringTransform(mutable, nil, "Traditional-Simplified" as CFString, false)
        return mutable as String
    }

    /// 简体 → 繁体
    static func toTraditional(_ text: String) -> String {
        let mutable = NSMutableString(string: text)
        CFStringTransform(mutable, nil, "Simplified-Traditional" as CFString, false)
        return mutable as String
    }
}
