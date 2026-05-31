import Foundation

enum Fmt {
    /// Currency symbol for a supported ISO code (matches the Settings picker). Falls back to the
    /// code itself for anything unmapped, so an unknown currency still reads sensibly.
    static func symbol(for code: String) -> String {
        switch code {
        case "USD", "CAD", "AUD": return "$"
        case "EUR": return "€"
        case "GBP": return "£"
        default: return code + " "
        }
    }

    static func currency(_ amount: Double, _ code: String = "USD") -> String {
        let sign = amount < 0 ? "-" : ""
        let abs = String(format: "%.2f", Swift.abs(amount))
        return "\(sign)\(symbol(for: code))\(abs)"
    }

    static func minutes(_ minutes: Double) -> String {
        if minutes == 0 { return "—" }
        let total = Int(minutes.rounded())
        let h = total / 60
        let m = total % 60
        if h == 0 { return "\(m)m" }
        if m == 0 { return "\(h)h" }
        return "\(h)h \(m)m"
    }

    static func seconds(_ seconds: Double) -> String {
        minutes(seconds / 60)
    }

    static func bytes(_ bytes: Int64) -> String {
        if bytes == 0 { return "0 B" }
        let units = ["B", "KB", "MB", "GB", "TB"]
        let k = 1024.0
        let exp = Int(log(Double(bytes)) / log(k))
        let val = Double(bytes) / pow(k, Double(exp))
        return String(format: "%.1f %@", val, units[min(exp, units.count - 1)])
    }
}

struct CostBreakdown {
    let filament: Double
    let electricity: Double
    let labor: Double
    let depreciation: Double
    let failureMarkup: Double
    let baseCost: Double
    let totalCost: Double
    let profit: Double
    let margin: Double
    let grams: Double
    let minutes: Double
    var revenue: Double = 0       // sales revenue (or manual salePrice fallback)
    var unitsSold: Int = 0        // total units across attributed sales
}

enum CostCalc {
    /// `sales` are the SaleRecords attributed to this project. When present, revenue is their
    /// summed netRevenue (gross + shipping - fees) and profit nets out the per-print cost times the
    /// units sold; otherwise it falls back to the project's single manual salePrice.
    static func calc(project: ProjectModel, filament: FilamentModel?, settings: AppSettings,
                     sales: [SaleRecord] = []) -> CostBreakdown {
        let grams = project.effectiveGrams
        let mins = project.effectiveMinutes
        let pricePerKg = filament?.pricePerKg ?? 25
        let filamentCost = (grams / 1000) * pricePerKg
        let electricityCost = (settings.printerWattage / 1000) * (mins / 60) * settings.electricityRate
        let rate = project.laborRate > 0 ? project.laborRate : settings.defaultLaborRate
        let laborCost = (project.laborMinutes / 60) * rate
        let depreciationCost = (mins / 60) * settings.wearDepreciation
        let baseCost = filamentCost + electricityCost + laborCost + depreciationCost
        let failureMarkup = baseCost * (settings.failureRatePercent / 100)
        let totalCost = baseCost + failureMarkup

        let revenue: Double
        let profit: Double
        if !sales.isEmpty {
            // Real sales: revenue from records, cost scaled by units sold.
            let unitsSold = sales.reduce(0) { $0 + max(1, $1.units) }
            revenue = sales.reduce(0) { $0 + $1.netRevenue }
            profit = revenue - totalCost * Double(unitsSold)
        } else {
            revenue = project.salePrice
            profit = project.salePrice - totalCost
        }
        let margin = revenue > 0 ? (profit / revenue) * 100 : 0

        return CostBreakdown(
            filament: filamentCost, electricity: electricityCost, labor: laborCost,
            depreciation: depreciationCost, failureMarkup: failureMarkup,
            baseCost: baseCost, totalCost: totalCost,
            profit: profit, margin: margin, grams: grams, minutes: mins,
            revenue: revenue, unitsSold: sales.reduce(0) { $0 + max(1, $1.units) }
        )
    }
}

enum FuzzyMatch {
    static func similarity(_ a: String, _ b: String) -> Double {
        let normA = a.lowercased().filter { $0.isLetter || $0.isNumber }
        let normB = b.lowercased().filter { $0.isLetter || $0.isNumber }
        if normA.isEmpty || normB.isEmpty { return 0 }
        if normA == normB { return 1 }
        if normA.contains(normB) || normB.contains(normA) { return 0.85 }
        let gramsA = Set(stride(from: 0, to: normA.count - 1, by: 1).compactMap { i -> String? in
            let start = normA.index(normA.startIndex, offsetBy: i)
            let end = normA.index(start, offsetBy: 2, limitedBy: normA.endIndex) ?? normA.endIndex
            return String(normA[start..<end])
        })
        let gramsB = Set(stride(from: 0, to: normB.count - 1, by: 1).compactMap { i -> String? in
            let start = normB.index(normB.startIndex, offsetBy: i)
            let end = normB.index(start, offsetBy: 2, limitedBy: normB.endIndex) ?? normB.endIndex
            return String(normB[start..<end])
        })
        let inter = gramsA.intersection(gramsB).count
        return Double(inter) / Double(Swift.max(gramsA.count, gramsB.count, 1))
    }

    static func matchProject(filename: String, projects: [ProjectModel]) -> ProjectModel? {
        let stripped = filename.replacingOccurrences(of: ".bgcode", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: ".gcode", with: "", options: .caseInsensitive)
        var best: ProjectModel? = nil
        var bestScore = 0.4
        for p in projects {
            let s = similarity(stripped, p.name)
            if s > bestScore { bestScore = s; best = p }
        }
        return best
    }
}
