import Foundation

/// 极简 ZIP 写入器（全部 store，不压缩）——用于导出 EPUB
enum ZipWriter {
    private static let crcTable: [UInt32] = {
        (0..<256).map { i -> UInt32 in
            var c = UInt32(i)
            for _ in 0..<8 { c = (c & 1) != 0 ? (0xEDB88320 ^ (c >> 1)) : (c >> 1) }
            return c
        }
    }()

    static func crc32(_ data: Data) -> UInt32 {
        var c: UInt32 = 0xFFFFFFFF
        for b in data { c = crcTable[Int((c ^ UInt32(b)) & 0xFF)] ^ (c >> 8) }
        return c ^ 0xFFFFFFFF
    }

    private static func le16(_ v: UInt16) -> Data {
        var x = v.littleEndian
        return Data(bytes: &x, count: 2)
    }

    private static func le32(_ v: UInt32) -> Data {
        var x = v.littleEndian
        return Data(bytes: &x, count: 4)
    }

    static func build(entries: [(name: String, data: Data)]) -> Data {
        var out = Data()
        var central = Data()
        var offset: UInt32 = 0

        for e in entries {
            let nameData = Data(e.name.utf8)
            let crc = crc32(e.data)
            let size = UInt32(e.data.count)

            var local = Data()
            local.append(le32(0x04034B50))
            local.append(le16(20))
            local.append(le16(0x0800))
            local.append(le16(0))
            local.append(le16(0))
            local.append(le16(0x0021))
            local.append(le32(crc))
            local.append(le32(size))
            local.append(le32(size))
            local.append(le16(UInt16(nameData.count)))
            local.append(le16(0))
            local.append(nameData)

            out.append(local)
            out.append(e.data)

            var c = Data()
            c.append(le32(0x02014B50))
            c.append(le16(20))
            c.append(le16(20))
            c.append(le16(0x0800))
            c.append(le16(0))
            c.append(le16(0))
            c.append(le16(0x0021))
            c.append(le32(crc))
            c.append(le32(size))
            c.append(le32(size))
            c.append(le16(UInt16(nameData.count)))
            c.append(le16(0))
            c.append(le16(0))
            c.append(le16(0))
            c.append(le16(0))
            c.append(le32(0))
            c.append(le32(offset))
            c.append(nameData)
            central.append(c)

            offset += UInt32(local.count + e.data.count)
        }

        let centralOffset = UInt32(out.count)
        out.append(central)

        var eocd = Data()
        eocd.append(le32(0x06054B50))
        eocd.append(le16(0))
        eocd.append(le16(0))
        eocd.append(le16(UInt16(entries.count)))
        eocd.append(le16(UInt16(entries.count)))
        eocd.append(le32(UInt32(central.count)))
        eocd.append(le32(centralOffset))
        eocd.append(le16(0))
        out.append(eocd)
        return out
    }
}
