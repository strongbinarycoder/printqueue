import Foundation

/// A spool reference decoded from a `pq://spool/<id>?...` deep link.
///
/// These URLs are produced by the swatch-card QR generator (see `SwatchCardView.qrPayload`).
/// Scanning one on the same device opens the existing spool; scanning a card printed on another
/// device carries enough of the spool's identity in query params to offer a one-tap import.
struct ScannedSpool: Identifiable, Equatable {
    let id: String
    var brand: String?
    var name: String?
    var type: String?
    var colorHex: String?
    /// "low-high" nozzle temp range, as printed on the card.
    var nozzle: String?
    /// "low-high" bed temp range.
    var bed: String?
    /// "min-max" fan percent range.
    var fan: String?
    /// Flow ratio, e.g. "0.98".
    var flow: String?

    /// Parses `pq://spool/<id>?b=&n=&t=&c=&nz=&bd=&fn=&fl=`. Returns nil for any other URL.
    static func parse(_ url: URL) -> ScannedSpool? {
        guard url.scheme?.lowercased() == "pq", url.host?.lowercased() == "spool" else { return nil }
        let id = url.lastPathComponent
        guard !id.isEmpty, id != "/" else { return nil }
        let comp = URLComponents(url: url, resolvingAgainstBaseURL: false)
        var q: [String: String] = [:]
        for item in comp?.queryItems ?? [] {
            if let v = item.value { q[item.name] = v }
        }
        return ScannedSpool(
            id: id,
            brand: q["b"], name: q["n"], type: q["t"], colorHex: q["c"],
            nozzle: q["nz"], bed: q["bd"], fan: q["fn"], flow: q["fl"]
        )
    }

    /// Parsed low/high ints from a "low-high" range string.
    private func range(_ s: String?) -> (Int, Int)? {
        guard let parts = s?.split(separator: "-"), parts.count == 2,
              let lo = Int(parts[0]), let hi = Int(parts[1]) else { return nil }
        return (lo, hi)
    }

    var nozzleRange: (Int, Int)? { range(nozzle) }
    var bedRange: (Int, Int)? { range(bed) }
    var fanRange: (Int, Int)? { range(fan) }
    var flowRatio: Double? { flow.flatMap(Double.init) }
}
