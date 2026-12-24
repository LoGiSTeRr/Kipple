import Foundation
import Compression

/// Looks inside a zip file without unpacking it: the list of what's in it, and single small files.
/// Word, PowerPoint, Excel, Pages, Numbers, Keynote, OpenDocument and EPUB files are all zips.
///
/// A downloaded zip can say anything about itself, so every offset and size is checked before it is used, and
/// no more than `maxFile` bytes are ever unpacked.
struct ZipReader {
    struct Entry: Equatable {
        var name: String
        var method: UInt16
        var compressedSize: Int
        var size: Int
        var headerOffset: Int
    }

    let entries: [Entry]
    private let url: URL

    static let maxFile = 4_000_000
    private static let maxDirectory = 8_000_000

    init?(url: URL) {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard let end = try? handle.seekToEnd(), end >= 22 else { return nil }
        // The table of contents is found from a record at the very end, which may be followed by a comment.
        let tailSize = min(end, 65_557)
        guard let tail = Self.read(handle, at: end - tailSize, count: Int(tailSize)),
              let record = tail.range(of: Data([0x50, 0x4B, 0x05, 0x06]), options: .backwards)?.lowerBound,
              let count = tail.uint16(record + 10), let directorySize = tail.uint32(record + 12),
              let directoryOffset = tail.uint32(record + 16),
              directorySize <= Self.maxDirectory, UInt64(directoryOffset) + UInt64(directorySize) <= end,
              let directory = Self.read(handle, at: UInt64(directoryOffset), count: directorySize) else { return nil }

        var entries: [Entry] = []
        var at = 0
        for _ in 0..<count {
            guard directory.uint32(at) == 0x02014B50, let method = directory.uint16(at + 10),
                  let compressed = directory.uint32(at + 20), let size = directory.uint32(at + 24),
                  let nameLength = directory.uint16(at + 28), let extraLength = directory.uint16(at + 30),
                  let commentLength = directory.uint16(at + 32), let offset = directory.uint32(at + 42),
                  let nameBytes = directory.slice(at + 46, nameLength) else { break }
            // Old Windows tools write names in the PC's own code page. Read as anything else they'd be garbage.
            if let name = String(data: nameBytes, encoding: .utf8) {
                entries.append(Entry(name: name, method: UInt16(method), compressedSize: compressed, size: size, headerOffset: offset))
            }
            at += 46 + nameLength + extraLength + commentLength
        }
        self.entries = entries
        self.url = url
    }

    /// The contents of one file in the zip, or its first `maxFile` bytes.
    func data(_ name: String) -> Data? {
        guard let entry = entries.first(where: { $0.name == name }),
              entry.size > 0, entry.compressedSize > 0, entry.compressedSize <= Self.maxFile,
              let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard let header = Self.read(handle, at: UInt64(entry.headerOffset), count: 30), header.uint32(0) == 0x04034B50,
              let nameLength = header.uint16(26), let extraLength = header.uint16(28),
              let packed = Self.read(handle, at: UInt64(entry.headerOffset + 30 + nameLength + extraLength), count: entry.compressedSize)
        else { return nil }
        switch entry.method {
        case 0: return packed
        case 8: return Self.inflate(packed, size: min(entry.size, Self.maxFile))
        default: return nil
        }
    }

    func text(_ name: String) -> String? {
        data(name).map { String(decoding: $0, as: UTF8.self) }
    }

    /// Unpacks "deflate" data. Never writes more than `size` bytes, whatever the data says.
    static func inflate(_ packed: Data, size: Int) -> Data? {
        guard !packed.isEmpty, size > 0, size <= maxFile else { return nil }
        var out = Data(count: size)
        let written = out.withUnsafeMutableBytes { target -> Int in
            packed.withUnsafeBytes { source -> Int in
                guard let to = target.bindMemory(to: UInt8.self).baseAddress,
                      let from = source.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(to, size, from, packed.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard written > 0 else { return nil }
        return out.prefix(written)
    }

    private static func read(_ handle: FileHandle, at offset: UInt64, count: Int) -> Data? {
        guard count > 0, (try? handle.seek(toOffset: offset)) != nil,
              let data = try? handle.read(upToCount: count), data.count == count else { return nil }
        return data
    }
}

extension Data {
    /// `count` bytes from `offset`, counted from the start of this data. Nil when they aren't all there.
    func slice(_ offset: Int, _ count: Int) -> Data? {
        guard offset >= 0, count >= 0, count <= self.count, offset <= self.count - count else { return nil }
        return Data(self[(startIndex + offset)..<(startIndex + offset + count)])
    }

    /// Little-endian numbers, as zip files store them.
    func uint16(_ offset: Int) -> Int? {
        guard let bytes = slice(offset, 2) else { return nil }
        return Int(bytes[0]) | Int(bytes[1]) << 8
    }

    func uint32(_ offset: Int) -> Int? {
        guard let low = uint16(offset), let high = uint16(offset + 2) else { return nil }
        return low | high << 16
    }

    /// Big-endian numbers, as Kindle books store them.
    func bigUInt16(_ offset: Int) -> Int? {
        guard let bytes = slice(offset, 2) else { return nil }
        return Int(bytes[0]) << 8 | Int(bytes[1])
    }

    func bigUInt32(_ offset: Int) -> Int? {
        guard let high = bigUInt16(offset), let low = bigUInt16(offset + 2) else { return nil }
        return high << 16 | low
    }
}
