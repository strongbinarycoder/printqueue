import Foundation

struct OpenPrintTagData {
    var materialClass: String = "FFF"
    var materialType: Int = 1
    var colorHex: String = ""
    var nominalWeightG: Double = 1000
    var containerWeightG: Double = 218
    var consumedWeightG: Double = 0
    var diameter: Double = 1.75
    var lengthM: Double = 0
    var nozzleTempMin: Int = 215
    var nozzleTempMax: Int = 225
    var bedTempMin: Int = 55
    var bedTempMax: Int = 60
    var vendorId: String = ""
    var batchId: String = ""
    var uuid: String = ""
    var tags: [String] = []
}

enum OpenPrintTagError: LocalizedError {
    case truncated
    case unsupported(UInt8)
    case oversized
    case tooDeep
    var errorDescription: String? {
        switch self {
        case .truncated: return "Truncated CBOR payload."
        case .unsupported(let b): return "Unsupported CBOR major type \(b >> 5)."
        case .oversized: return "CBOR length exceeds payload bounds."
        case .tooDeep: return "CBOR nesting too deep."
        }
    }
}

/// Minimal CBOR decoder. Handles the major types OpenPrintTag uses:
/// 0 unsigned, 1 negative, 2 byte string, 3 text string, 4 array, 5 map, 7 simple/false/true/null.
///
/// Input is untrusted (NFC tag / QR contents), so every length is validated against the
/// remaining bytes before allocating, integer conversions use `Int(exactly:)`, and recursion
/// is bounded by `maxDepth`. OpenPrintTag payloads are small flat key/value maps in practice.
enum CBOR {
    /// Max nesting depth. OPT tags are flat maps; 32 is far beyond any legitimate payload.
    private static let maxDepth = 32

    static func decode(_ data: Data) throws -> Any {
        var idx = 0
        return try decodeAny(data, &idx, depth: 0)
    }

    /// Converts a CBOR length argument to a count of remaining bytes, rejecting any value that
    /// overflows `Int` or exceeds the bytes left in the buffer. Since every array/map element and
    /// every string byte consumes at least one input byte, a length larger than what remains can
    /// never be satisfied and is rejected before allocation.
    private static func boundedCount(_ arg: UInt64, _ idx: Int, _ data: Data) throws -> Int {
        guard let n = Int(exactly: arg), n <= data.count - idx else { throw OpenPrintTagError.oversized }
        return n
    }

    private static func decodeAny(_ data: Data, _ idx: inout Int, depth: Int) throws -> Any {
        guard depth <= maxDepth else { throw OpenPrintTagError.tooDeep }
        guard idx < data.count else { throw OpenPrintTagError.truncated }
        let ib = data[idx]; idx += 1
        let mt = ib >> 5
        let info = ib & 0x1f
        let arg = try readArg(data, &idx, info: info)
        switch mt {
        case 0: return arg
        case 1:
            // -1 - arg; guard the Int64 conversion so a huge arg can't trap.
            guard let signed = Int64(exactly: arg) else { throw OpenPrintTagError.oversized }
            return -signed - 1
        case 2:
            let n = try boundedCount(arg, idx, data)
            let bytes = data.subdata(in: idx ..< idx + n); idx += n
            return bytes
        case 3:
            let n = try boundedCount(arg, idx, data)
            let bytes = data.subdata(in: idx ..< idx + n); idx += n
            return String(data: bytes, encoding: .utf8) ?? ""
        case 4:
            // Each element is at least one byte, so the count cannot exceed remaining bytes.
            let count = try boundedCount(arg, idx, data)
            var arr: [Any] = []
            arr.reserveCapacity(count)
            for _ in 0 ..< count { arr.append(try decodeAny(data, &idx, depth: depth + 1)) }
            return arr
        case 5:
            // Each entry is a key + value (>= 2 bytes), so cap the pair count at half the remainder.
            let count = try boundedCount(arg, idx, data)
            guard count <= (data.count - idx) / 2 || count == 0 else { throw OpenPrintTagError.oversized }
            var map: [String: Any] = [:]
            for _ in 0 ..< count {
                let k = try decodeAny(data, &idx, depth: depth + 1)
                let v = try decodeAny(data, &idx, depth: depth + 1)
                map[String(describing: k)] = v
            }
            return map
        case 7:
            switch info {
            case 20: return false
            case 21: return true
            case 22, 23: return Optional<Any>.none as Any
            default: return UInt64(info)
            }
        default:
            throw OpenPrintTagError.unsupported(ib)
        }
    }

    private static func readArg(_ data: Data, _ idx: inout Int, info: UInt8) throws -> UInt64 {
        if info < 24 { return UInt64(info) }
        switch info {
        case 24:
            guard idx + 1 <= data.count else { throw OpenPrintTagError.truncated }
            let v = data[idx]; idx += 1; return UInt64(v)
        case 25:
            guard idx + 2 <= data.count else { throw OpenPrintTagError.truncated }
            let v = UInt64(data[idx]) << 8 | UInt64(data[idx + 1]); idx += 2; return v
        case 26:
            guard idx + 4 <= data.count else { throw OpenPrintTagError.truncated }
            var v: UInt64 = 0
            for i in 0 ..< 4 { v = (v << 8) | UInt64(data[idx + i]) }
            idx += 4; return v
        case 27:
            guard idx + 8 <= data.count else { throw OpenPrintTagError.truncated }
            var v: UInt64 = 0
            for i in 0 ..< 8 { v = (v << 8) | UInt64(data[idx + i]) }
            idx += 8; return v
        default:
            throw OpenPrintTagError.truncated
        }
    }
}

enum OpenPrintTag {
    static func decode(_ data: Data) throws -> OpenPrintTagData {
        let any = try CBOR.decode(data)
        guard let map = any as? [String: Any] else { return OpenPrintTagData() }
        var d = OpenPrintTagData()
        d.materialClass = (map["mc"] ?? map["material_class"]) as? String ?? "FFF"
        d.materialType = intFrom(map["mt"] ?? map["material_type"]) ?? 1
        d.colorHex = (map["color"] ?? map["c"]) as? String ?? ""
        d.nominalWeightG = doubleFrom(map["nw"] ?? map["nominal_weight_g"]) ?? 1000
        d.containerWeightG = doubleFrom(map["cw"] ?? map["container_weight_g"]) ?? 218
        d.consumedWeightG = doubleFrom(map["used"] ?? map["consumed_weight_g"]) ?? 0
        d.diameter = doubleFrom(map["d"] ?? map["diameter"]) ?? 1.75
        d.lengthM = doubleFrom(map["len"] ?? map["length_m"]) ?? 0
        d.nozzleTempMin = intFrom(map["ntMin"] ?? map["nozzle_temp_min"]) ?? 215
        d.nozzleTempMax = intFrom(map["ntMax"] ?? map["nozzle_temp_max"]) ?? 225
        d.bedTempMin = intFrom(map["btMin"] ?? map["bed_temp_min"]) ?? 55
        d.bedTempMax = intFrom(map["btMax"] ?? map["bed_temp_max"]) ?? 60
        d.vendorId = (map["vendor"] ?? map["vendor_id"]) as? String ?? ""
        d.batchId = (map["batch"] ?? map["batch_id"]) as? String ?? ""
        d.uuid = (map["uuid"] ?? "") as? String ?? ""
        d.tags = (map["tags"] as? [Any])?.compactMap { $0 as? String } ?? []
        return d
    }

    /// Parses Prusament QR URLs like:
    /// https://prusament.com/spool?t=PLA&c=4a2670&w=1000&l=330&b=PR-X-26&u=uuid&n=Galaxy+Purple
    static func parsePrusamentQR(_ urlString: String) -> [String: String]? {
        guard let url = URL(string: urlString.trimmingCharacters(in: .whitespacesAndNewlines)),
              let comp = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        var out: [String: String] = [:]
        for item in comp.queryItems ?? [] {
            if let v = item.value { out[item.name.lowercased()] = v }
        }
        if out.isEmpty { return nil }
        return out
    }

    private static func doubleFrom(_ any: Any?) -> Double? {
        if let d = any as? Double { return d }
        if let u = any as? UInt64 { return Double(u) }
        if let i = any as? Int64 { return Double(i) }
        if let s = any as? String { return Double(s) }
        return nil
    }
    private static func intFrom(_ any: Any?) -> Int? {
        if let d = doubleFrom(any) { return Int(d) }
        return nil
    }
}
