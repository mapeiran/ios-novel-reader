import Foundation

/// 极简 ZIP 生成（store，无压缩）：用于「压缩分享」选中书籍。
enum SimpleZip {
    private static let crcTable: [UInt32] = {
        var t = [UInt32](repeating: 0, count: 256)
        for i in 0..<256 {
            var c = UInt32(i)
            for _ in 0..<8 { c = (c & 1) != 0 ? (0xEDB88320 ^ (c >> 1)) : (c >> 1) }
            t[i] = c
        }
        return t
    }()

    private static func crc32(_ data: Data) -> UInt32 {
        var c: UInt32 = 0xFFFFFFFF
        for b in data { c = crcTable[Int((c ^ UInt32(b)) & 0xFF)] ^ (c >> 8) }
        return c ^ 0xFFFFFFFF
    }

    static func makeZip(files: [(name: String, url: URL)], to dest: URL) throws {
        var out = Data()
        var central = Data()
        var offset: UInt32 = 0
        for f in files {
            let fileData = try Data(contentsOf: f.url)
            let crc = crc32(fileData)
            var nameData = Data(f.name.utf8)
            if nameData.isEmpty { nameData = Data("file.txt".utf8) }
            let size = UInt32(fileData.count)
            let nameLen = UInt16(min(nameData.count, 65000))

            var lh = Data()
            lh.appendLE32(0x04034b50)
            lh.appendLE16(20)
            lh.appendLE16(0)
            lh.appendLE16(0)
            lh.appendLE16(0)
            lh.appendLE16(0)
            lh.appendLE32(crc)
            lh.appendLE32(size)
            lh.appendLE32(size)
            lh.appendLE16(nameLen)
            lh.appendLE16(0)
            lh.append(nameData)
            out.append(lh)
            out.append(fileData)

            var ch = Data()
            ch.appendLE32(0x02014b50)
            ch.appendLE16(20)
            ch.appendLE16(20)
            ch.appendLE16(0)
            ch.appendLE16(0)
            ch.appendLE16(0)
            ch.appendLE16(0)
            ch.appendLE32(crc)
            ch.appendLE32(size)
            ch.appendLE32(size)
            ch.appendLE16(nameLen)
            ch.appendLE16(0)
            ch.appendLE16(0)
            ch.appendLE16(0)
            ch.appendLE16(0)
            ch.appendLE32(0)
            ch.appendLE32(offset)
            ch.append(nameData)
            central.append(ch)

            offset = UInt32(out.count)
        }
        let cdOffset = UInt32(out.count)
        out.append(central)

        var eocd = Data()
        eocd.appendLE32(0x06054b50)
        eocd.appendLE16(0)
        eocd.appendLE16(0)
        eocd.appendLE16(UInt16(min(files.count, 65000)))
        eocd.appendLE16(UInt16(min(files.count, 65000)))
        eocd.appendLE32(UInt32(central.count))
        eocd.appendLE32(cdOffset)
        eocd.appendLE16(0)
        out.append(eocd)

        try out.write(to: dest, options: .atomic)
    }
}

private extension Data {
    mutating func appendLE16(_ v: UInt16) {
        var x = v.littleEndian
        Swift.withUnsafeBytes(of: &x) { append(contentsOf: $0) }
    }
    mutating func appendLE32(_ v: UInt32) {
        var x = v.littleEndian
        Swift.withUnsafeBytes(of: &x) { append(contentsOf: $0) }
    }
}