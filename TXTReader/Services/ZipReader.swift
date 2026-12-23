import Foundation
import Compression

enum ZipError: LocalizedError {
    case notZip
    case badEntry
    case passwordRequired
    case badPassword

    var errorDescription: String? {
        switch self {
        case .notZip: return "不是有效的 ZIP/EPUB 文件"
        case .badEntry: return "ZIP 条目解压失败"
        case .passwordRequired: return "这个压缩包有密码"
        case .badPassword: return "密码错误"
        }
    }
}

/// 最小 ZIP 读取器（EPUB 用）：解析中央目录 + Compression inflate
struct ZipReader {
    private struct Entry {
        let localOffset: Int
        let compressedSize: Int
        let size: Int
        let method: UInt16
        let flags: UInt16
        let crc: UInt32
    }

    private let bytes: [UInt8]
    private let entries: [String: Entry]

    init(data: Data) throws {
        let bytes = [UInt8](data)
        self.bytes = bytes

        let eocdSig: [UInt8] = [0x50, 0x4B, 0x05, 0x06]
        guard let eocd = Self.findLast(bytes, eocdSig) else { throw ZipError.notZip }

        let total = Int(Self.u16(bytes, eocd + 10))
        let cdOffset = Int(Self.u32(bytes, eocd + 16))

        var map: [String: Entry] = [:]
        var p = cdOffset
        for _ in 0..<total {
            guard p + 46 <= bytes.count, Self.u32(bytes, p) == 0x02014B50 else { break }
            let flags = Self.u16(bytes, p + 8)
            let method = Self.u16(bytes, p + 10)
            let crc = Self.u32(bytes, p + 16)
            let compSize = Int(Self.u32(bytes, p + 20))
            let size = Int(Self.u32(bytes, p + 24))
            let nameLen = Int(Self.u16(bytes, p + 28))
            let extraLen = Int(Self.u16(bytes, p + 30))
            let commentLen = Int(Self.u16(bytes, p + 32))
            let localOffset = Int(Self.u32(bytes, p + 42))

            let nameStart = p + 46
            guard nameStart + nameLen <= bytes.count else { break }
            let nameData = Data(bytes[nameStart..<(nameStart + nameLen)])
            let name: String
            if flags & 0x0800 != 0 {
                name = String(data: nameData, encoding: .utf8) ?? String(decoding: nameData, as: UTF8.self)
            } else {
                name = String(data: nameData, encoding: .utf8) ?? String(decoding: nameData, as: UTF8.self)
            }
            map[name] = Entry(localOffset: localOffset, compressedSize: compSize, size: size, method: method, flags: flags, crc: crc)
            p += 46 + nameLen + extraLen + commentLen
        }
        entries = map
    }

    var names: [String] { Array(entries.keys) }

    func contains(_ name: String) -> Bool { entries[name] != nil }

    var hasEncryptedEntries: Bool { entries.values.contains { $0.flags & 1 != 0 } }

    func data(for name: String, password: String? = nil) -> Data? {
        guard let entry = entries[name],
              entry.localOffset + 30 <= bytes.count,
              Self.u32(bytes, entry.localOffset) == 0x04034B50 else { return nil }

        let nameLen = Int(Self.u16(bytes, entry.localOffset + 26))
        let extraLen = Int(Self.u16(bytes, entry.localOffset + 28))
        let start = entry.localOffset + 30 + nameLen + extraLen
        guard start + entry.compressedSize <= bytes.count else { return nil }
        var comp = Data(bytes[start..<(start + entry.compressedSize)])

        if entry.flags & 1 != 0 {
            guard let password, !password.isEmpty,
                  let decrypted = Self.decryptZipCrypto(comp, password: password),
                  decrypted.count > 12 else { return nil }

            // 校验密码：加密头最后一字节 == CRC 高字节（或 data descriptor 时 mod time 高字节）
            let checkByte: UInt8
            if entry.flags & 8 != 0 {
                checkByte = UInt8((Self.u16(bytes, entry.localOffset + 10) >> 8) & 0xFF)
            } else {
                checkByte = UInt8((entry.crc >> 24) & 0xFF)
            }
            guard decrypted[11] == checkByte else { return nil }
            comp = decrypted.subdata(in: 12..<decrypted.count)
        }

        if entry.method == 0 { return comp }
        if entry.method == 8 { return Self.inflate(comp, expected: entry.size) }
        return nil
    }

    // MARK: - 字节工具

    private static func decryptZipCrypto(_ data: Data, password: String) -> Data? {
        guard data.count >= 12 else { return nil }
        var k0: UInt32 = 0x12345678
        var k1: UInt32 = 0x23456789
        var k2: UInt32 = 0x34567890

        func crcByte(_ x: UInt32, _ c: UInt8) -> UInt32 {
            ZipWriter.crcTable[Int((x ^ UInt32(c)) & 0xFF)] ^ (x >> 8)
        }
        func update(_ c: UInt8) {
            k0 = crcByte(k0, c)
            k1 = (k1 &+ (k0 & 0xFF)) &* 134775813 &+ 1
            k2 = crcByte(k2, UInt8((k1 >> 24) & 0xFF))
        }
        func decryptByte() -> UInt8 {
            let temp = UInt32(UInt16((k2 | 2) & 0xFFFF))
            return UInt8(((temp &* (temp ^ 1)) >> 8) & 0xFF)
        }

        for c in password.utf8 { update(c) }

        var out = Data()
        out.reserveCapacity(data.count)
        for b in data {
            let p = b ^ decryptByte()
            update(p)
            out.append(p)
        }
        return out
    }

    private static func u16(_ b: [UInt8], _ o: Int) -> UInt16 {
        guard o + 2 <= b.count else { return 0 }
        return UInt16(b[o]) | (UInt16(b[o + 1]) << 8)
    }

    private static func u32(_ b: [UInt8], _ o: Int) -> UInt32 {
        guard o + 4 <= b.count else { return 0 }
        return UInt32(b[o]) | (UInt32(b[o + 1]) << 8) | (UInt32(b[o + 2]) << 16) | (UInt32(b[o + 3]) << 24)
    }

    private static func findLast(_ b: [UInt8], _ sig: [UInt8]) -> Int? {
        guard b.count >= sig.count else { return nil }
        var i = b.count - sig.count
        while i >= 0 {
            if b[i] == sig[0], b[i + 1] == sig[1], b[i + 2] == sig[2], b[i + 3] == sig[3] { return i }
            i -= 1
        }
        return nil
    }

    private static func inflate(_ input: Data, expected: Int) -> Data? {
        if expected <= 0 { return Data() }
        let dst = UnsafeMutablePointer<UInt8>.allocate(capacity: expected)
        defer { dst.deallocate() }
        let size = input.withUnsafeBytes { raw -> Int in
            guard let src = raw.bindMemory(to: UInt8.self).baseAddress else { return 0 }
            return compression_decode_buffer(dst, expected, src, input.count, nil, COMPRESSION_ZLIB)
        }
        guard size > 0 || expected == 0 else { return nil }
        return Data(bytes: dst, count: size)
    }
}
