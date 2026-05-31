import Foundation
import Compression

/// Minimal reader for Prusa binary G-code (.bgcode) that extracts the Print Metadata block.
///
/// We only need the small key/value metadata (filament used, print time), not the actual
/// G-code. bgcode layout (see github.com/prusa3d/libbgcode specifications):
///   - 10-byte file header: magic "GCDE" (4) + version u32 + checksum_type u16
///   - then blocks, each: type u16, compression u16, uncompressed_size u32,
///     [compressed_size u32 if compression != 0], then block-specific params, then data,
///     then a checksum (4 bytes when checksum_type == 1 / CRC32).
///   - block-specific params: metadata blocks (types 0,2,3,4) have a u16 `encoding`;
///     thumbnail blocks (type 5) have format/width/height (3 × u16).
///
/// The Print Metadata block (type 4) is INI-style text, typically Deflate-compressed - which
/// `Compression`/zlib handles natively, so no Heatshrink/MeatPack codec is required here.
enum BGCodeMetadata {
    /// Filament grams parsed from a bgcode file's Print Metadata, or nil if not found.
    static func filamentGrams(from data: Data) -> Double? {
        guard let meta = printMetadata(from: data) else { return nil }
        // PrusaSlicer writes "total filament used [g]=57.37" and "filament used [g]=57.37".
        for key in ["total filament used [g]", "filament used [g]"] {
            if let v = meta[key], let g = Double(v) { return g }
        }
        return nil
    }

    /// Parses the Print Metadata block into key/value pairs. Returns nil if the file isn't
    /// valid bgcode or has no Print Metadata block.
    static func printMetadata(from data: Data) -> [String: String]? {
        let bytes = [UInt8](data)
        guard bytes.count >= 10, bytes[0] == 0x47, bytes[1] == 0x43, bytes[2] == 0x44, bytes[3] == 0x45 else {
            return nil  // not "GCDE"
        }
        let checksumType = u16(bytes, 8)
        let checksumSize = checksumType == 0 ? 0 : 4

        var idx = 10
        while idx + 8 <= bytes.count {
            let type = u16(bytes, idx)
            let comp = u16(bytes, idx + 2)
            let uSize = Int(u32(bytes, idx + 4))
            var p = idx + 8
            var cSize = uSize
            if comp != 0 {
                guard p + 4 <= bytes.count else { return nil }
                cSize = Int(u32(bytes, p)); p += 4
            }
            // Block-specific parameters before the data payload.
            switch type {
            case 0, 2, 3, 4: p += 2          // metadata blocks: u16 encoding
            case 5:          p += 6          // thumbnail: format/width/height
            default: break
            }
            let dataStart = p
            guard dataStart + cSize <= bytes.count else { return nil }

            if type == 4 {  // Print Metadata
                let payload = Data(bytes[dataStart..<dataStart + cSize])
                let raw = comp == 1 ? inflate(payload, expectedSize: uSize) : payload
                guard let raw, let text = String(data: raw, encoding: .utf8) else { return nil }
                return parseINI(text)
            }
            idx = dataStart + cSize + checksumSize
        }
        return nil
    }

    // MARK: - Helpers

    private static func u16(_ b: [UInt8], _ o: Int) -> Int { Int(b[o]) | (Int(b[o + 1]) << 8) }
    private static func u32(_ b: [UInt8], _ o: Int) -> UInt32 {
        UInt32(b[o]) | (UInt32(b[o + 1]) << 8) | (UInt32(b[o + 2]) << 16) | (UInt32(b[o + 3]) << 24)
    }

    /// Inflates raw DEFLATE/zlib data. bgcode uses zlib-wrapped deflate for metadata.
    private static func inflate(_ data: Data, expectedSize: Int) -> Data? {
        // zlib stream has a 2-byte header; Compression's ZLIB algorithm expects raw deflate,
        // so skip the 2-byte zlib header and ignore the trailing 4-byte Adler checksum.
        guard data.count > 6 else { return nil }
        let rawDeflate = data.subdata(in: 2..<data.count)
        let capacity = max(expectedSize, 1) + 64
        var out = Data(count: capacity)
        let written = out.withUnsafeMutableBytes { dst -> Int in
            rawDeflate.withUnsafeBytes { src -> Int in
                compression_decode_buffer(
                    dst.bindMemory(to: UInt8.self).baseAddress!, capacity,
                    src.bindMemory(to: UInt8.self).baseAddress!, rawDeflate.count,
                    nil, COMPRESSION_ZLIB
                )
            }
        }
        guard written > 0 else { return nil }
        out.removeSubrange(written..<out.count)
        return out
    }

    /// Parses "key=value" lines (PrusaSlicer metadata is INI-style, ';'-comment tolerant).
    private static func parseINI(_ text: String) -> [String: String] {
        var out: [String: String] = [:]
        for line in text.split(whereSeparator: { $0 == "\n" || $0 == "\r" }) {
            guard let eq = line.firstIndex(of: "=") else { continue }
            let key = line[..<eq].trimmingCharacters(in: .whitespaces)
            let value = line[line.index(after: eq)...].trimmingCharacters(in: .whitespaces)
            if !key.isEmpty { out[key] = value }
        }
        return out
    }
}
