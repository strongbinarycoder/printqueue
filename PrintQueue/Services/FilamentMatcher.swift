import Foundation
import SwiftData

/// Links a project to a filament spool using the filament details a bgcode file records (vendor,
/// type, color, cost). The bgcode reflects the slicing profile the user picked - which for Prusa
/// users is usually the real material (e.g. "Prusament PETG"), though the profile color may differ
/// slightly from the physical spool's OPT color, so color matching is nearest-match, not exact.
enum FilamentMatcher {
    /// Finds the best matching spool in `inventory` for the given bgcode filament, or nil if none
    /// is close enough. Requires same material type; ranks by vendor match then color distance.
    static func bestMatch(for f: BGCodeFilament, in inventory: [FilamentModel]) -> FilamentModel? {
        guard let type = f.type?.uppercased() else { return nil }
        let sameType = inventory.filter { $0.type.uppercased() == type }
        guard !sameType.isEmpty else { return nil }

        let wantVendor = f.vendor?.lowercased()
        let wantColor = f.colorHex.flatMap(rgb)

        // Score: vendor match dominates (penalty exceeds the max color distance of ~441 so a
        // vendor match always beats a mere color match); color proximity breaks ties within a
        // vendor. Lower score = better.
        func score(_ spool: FilamentModel) -> Double {
            var s = 0.0
            if let wantVendor, !wantVendor.isEmpty {
                s += spool.brand.lowercased() == wantVendor ? 0 : 1000
            }
            if let wantColor, let spoolColor = rgb(spool.colorHex) {
                s += colorDistance(wantColor, spoolColor)
            } else {
                s += 50  // unknown color: mild penalty, don't block a vendor+type match
            }
            return s
        }

        let ranked = sameType.min { score($0) < score($1) }
        guard let best = ranked else { return nil }
        // Accept if vendor matches, or color is reasonably close (distance < ~120 of 441 max).
        let vendorOK = wantVendor.map { best.brand.lowercased() == $0 } ?? false
        let colorOK: Bool = {
            guard let wantColor, let bc = rgb(best.colorHex) else { return false }
            return colorDistance(wantColor, bc) < 120
        }()
        return (vendorOK || colorOK) ? best : nil
    }

    /// Creates a new inventory spool from bgcode filament details (used when no match exists).
    static func makeSpool(from f: BGCodeFilament) -> FilamentModel {
        let type = f.type?.uppercased() ?? "PLA"
        let brand = f.vendor?.isEmpty == false ? f.vendor! : "Generic"
        let color = normalizeHex(f.colorHex) ?? "#888888"
        let name = "\(brand) \(type)"
        let spool = FilamentModel(name: name, brand: brand, type: type, colorHex: color)
        if let cost = f.costPerKg, cost > 0 { spool.pricePerKg = cost }
        if let mvs = f.maxVolumetricSpeed, mvs > 0 { spool.maxVolumetricSpeed = mvs }
        return spool
    }

    /// Applies a filament to a project: sets the denormalized fields the card displays and the
    /// filamentId link used for inventory weight tracking.
    static func apply(_ spool: FilamentModel, to project: ProjectModel) {
        project.filamentId = spool.id
        project.filamentName = spool.name
        project.filamentType = spool.type
        project.filamentColorHex = spool.colorHex
    }

    // MARK: - Color helpers

    private static func normalizeHex(_ s: String?) -> String? {
        guard let s, !s.isEmpty else { return nil }
        let h = s.hasPrefix("#") ? s : "#\(s)"
        return h
    }

    private static func rgb(_ hex: String?) -> (Double, Double, Double)? {
        guard let hex else { return nil }
        let s = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard s.count == 6, let v = Int(s, radix: 16) else { return nil }
        return (Double((v >> 16) & 0xFF), Double((v >> 8) & 0xFF), Double(v & 0xFF))
    }

    /// Euclidean RGB distance (0 = identical, ~441 = black vs white).
    private static func colorDistance(_ a: (Double, Double, Double), _ b: (Double, Double, Double)) -> Double {
        let dr = a.0 - b.0, dg = a.1 - b.1, db = a.2 - b.2
        return (dr * dr + dg * dg + db * db).squareRoot()
    }
}
