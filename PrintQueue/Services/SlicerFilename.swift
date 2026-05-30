import Foundation

/// Parses PrusaSlicer output filenames into project fields.
///
/// PrusaSlicer encodes settings into the filename, e.g.
///   "Dandy shipping label pasting tool_0.4n_0.2mm_PETG_COREONEL_3h9m.bgcode"
/// breaks down as: <name>_<nozzle>n_<layer>mm_<material>_<printer>_<time>.<ext>
///
/// The project name itself can contain spaces and underscores, so we anchor on the
/// "_<nozzle>n_<layer>mm_" marker rather than splitting blindly on "_". Files that don't
/// match the pattern still import cleanly with just a tidied-up name.
struct SlicerFilename {
    var name: String
    var nozzle: Double?        // mm, e.g. 0.4
    var layerHeight: Double?   // mm, e.g. 0.2
    var material: String?      // e.g. "PETG"
    var minutes: Double?       // estimated print time in minutes

    /// Marker like "_0.4n_0.2mm_" that separates the name from the slicer suffix.
    private static let marker = try! NSRegularExpression(
        pattern: #"_(\d+(?:\.\d+)?)n_(\d+(?:\.\d+)?)mm_"#
    )

    static func parse(_ filename: String) -> SlicerFilename {
        // Strip a trailing extension (.bgcode / .gcode / .gco).
        let stem = stripExtension(filename)
        let ns = stem as NSString
        let full = NSRange(location: 0, length: ns.length)

        guard let m = marker.firstMatch(in: stem, range: full) else {
            // No slicer suffix: import with a cleaned name only.
            return SlicerFilename(name: cleanName(stem), nozzle: nil, layerHeight: nil, material: nil, minutes: nil)
        }

        let rawName = ns.substring(to: m.range.location)
        let nozzle = Double(ns.substring(with: m.range(at: 1)))
        let layer = Double(ns.substring(with: m.range(at: 2)))

        // Suffix after the marker: "<MATERIAL>_<PRINTER>_<time>"
        let suffix = ns.substring(from: m.range.location + m.range.length)
        let parts = suffix.split(separator: "_").map(String.init)
        let material = parts.first.map { $0.uppercased() }
        let minutes = parts.compactMap { parseDuration($0) }.last  // time token is last

        return SlicerFilename(
            name: cleanName(rawName),
            nozzle: nozzle,
            layerHeight: layer,
            material: material,
            minutes: minutes
        )
    }

    /// Removes a trailing print-file extension and any "[N]" re-slice suffix PrusaSlicer adds
    /// to duplicate exports (e.g. "name_..._3h9m[1].bgcode" -> "name_..._3h9m").
    private static func stripExtension(_ s: String) -> String {
        var out = s
        for ext in [".bgcode", ".gcode", ".gco"] {
            if out.lowercased().hasSuffix(ext) { out = String(out.dropLast(ext.count)); break }
        }
        // Drop a trailing "[123]" copy marker if present.
        if let r = out.range(of: #"\[\d+\]$"#, options: .regularExpression) {
            out.removeSubrange(r)
        }
        return out
    }

    /// Turns "buck_converter_bracket" into "Buck Converter Bracket"; leaves names that
    /// already contain spaces mostly intact (just trims and collapses separators).
    private static func cleanName(_ raw: String) -> String {
        let spaced = raw.replacingOccurrences(of: "_", with: " ")
        let collapsed = spaced.split(whereSeparator: { $0 == " " }).joined(separator: " ")
        return collapsed.trimmingCharacters(in: .whitespaces)
    }

    /// Parses a duration token like "3h9m", "17h4m", "5h0m", "3m", "45s" into minutes.
    /// Returns nil if the token has no h/m/s units (so material/printer tokens are ignored).
    static func parseDuration(_ token: String) -> Double? {
        let re = try! NSRegularExpression(pattern: #"^(?:(\d+)h)?(?:(\d+)m)?(?:(\d+)s)?$"#)
        let ns = token as NSString
        guard let m = re.firstMatch(in: token, range: NSRange(location: 0, length: ns.length)) else { return nil }
        func group(_ i: Int) -> Double {
            let r = m.range(at: i)
            return r.location == NSNotFound ? 0 : (Double(ns.substring(with: r)) ?? 0)
        }
        let h = group(1), mins = group(2), s = group(3)
        let total = h * 60 + mins + s / 60
        return total > 0 ? total : nil
    }
}
