import Foundation

/// Seed library of well-known brand + material profiles.
/// Values cribbed from manufacturer datasheets and the public crowdsourced
/// 3dfilamentprofiles.com database. Each profile pre-fills nozzle, bed, fan,
/// flow, and other slicer calibration values when added as a new spool.
struct FilamentProfile: Identifiable, Hashable {
    let id: String
    let brand: String
    let line: String                // e.g. "PLA Basic", "PolyTerra PLA", "ASA Pro"
    let material: String            // PLA / PETG / ABS / TPU / PA-CF / PC / ASA / PA612-CF
    let nozzleMin: Int
    let nozzleMax: Int
    let bedMin: Int
    let bedMax: Int
    let fanMin: Int
    let fanMax: Int
    let flowRatio: Double
    let maxVolumetricSpeed: Double  // mm³/s; 0 = unknown
    let pressureAdvance: Double     // K-value; 0 = unknown
    let softeningTempC: Int         // 0 = unknown
    let dryingRequired: Bool
    let dryTempC: Int
    let dryHours: Int
    let emptySpoolWeightG: Double
    let suggestedPricePerKg: Double
    let notes: String

    var displayName: String { "\(brand) · \(line)" }
}

enum FilamentDefaults {
    static let all: [FilamentProfile] = [
        // ── Bambu Lab ───────────────────────────────────────────────
        FilamentProfile(id: "bambu-pla-basic", brand: "Bambu Lab", line: "PLA Basic", material: "PLA",
                        nozzleMin: 190, nozzleMax: 230, bedMin: 35, bedMax: 60, fanMin: 100, fanMax: 100,
                        flowRatio: 0.98, maxVolumetricSpeed: 21, pressureAdvance: 0.020, softeningTempC: 55,
                        dryingRequired: false, dryTempC: 55, dryHours: 8, emptySpoolWeightG: 252,
                        suggestedPricePerKg: 24.99, notes: "Default Bambu profile, ships in X1C/P1/A1 starter slicer."),
        FilamentProfile(id: "bambu-pla-matte", brand: "Bambu Lab", line: "PLA Matte", material: "PLA",
                        nozzleMin: 190, nozzleMax: 230, bedMin: 35, bedMax: 60, fanMin: 100, fanMax: 100,
                        flowRatio: 0.96, maxVolumetricSpeed: 16, pressureAdvance: 0.020, softeningTempC: 55,
                        dryingRequired: false, dryTempC: 55, dryHours: 8, emptySpoolWeightG: 252,
                        suggestedPricePerKg: 27.99, notes: "Filled PLA, lower MVS."),
        FilamentProfile(id: "bambu-petg-hf", brand: "Bambu Lab", line: "PETG HF", material: "PETG",
                        nozzleMin: 240, nozzleMax: 260, bedMin: 70, bedMax: 80, fanMin: 50, fanMax: 100,
                        flowRatio: 0.95, maxVolumetricSpeed: 25, pressureAdvance: 0.040, softeningTempC: 75,
                        dryingRequired: true, dryTempC: 65, dryHours: 6, emptySpoolWeightG: 252,
                        suggestedPricePerKg: 27.99, notes: "High-flow PETG, tuned for Bambu printers."),
        FilamentProfile(id: "bambu-asa", brand: "Bambu Lab", line: "ASA", material: "ASA",
                        nozzleMin: 240, nozzleMax: 270, bedMin: 90, bedMax: 100, fanMin: 0, fanMax: 30,
                        flowRatio: 0.95, maxVolumetricSpeed: 14, pressureAdvance: 0.045, softeningTempC: 100,
                        dryingRequired: true, dryTempC: 80, dryHours: 8, emptySpoolWeightG: 252,
                        suggestedPricePerKg: 32.99, notes: "Outdoor / UV-stable."),
        FilamentProfile(id: "bambu-pacf", brand: "Bambu Lab", line: "PA-CF", material: "PA-CF",
                        nozzleMin: 270, nozzleMax: 290, bedMin: 80, bedMax: 90, fanMin: 0, fanMax: 50,
                        flowRatio: 0.92, maxVolumetricSpeed: 8, pressureAdvance: 0.055, softeningTempC: 180,
                        dryingRequired: true, dryTempC: 80, dryHours: 12, emptySpoolWeightG: 252,
                        suggestedPricePerKg: 64.99, notes: "Hardened steel nozzle required."),

        // ── Prusament ──────────────────────────────────────────────
        FilamentProfile(id: "prusament-pla", brand: "Prusament", line: "PLA", material: "PLA",
                        nozzleMin: 215, nozzleMax: 225, bedMin: 55, bedMax: 60, fanMin: 100, fanMax: 100,
                        flowRatio: 0.98, maxVolumetricSpeed: 15, pressureAdvance: 0.040, softeningTempC: 55,
                        dryingRequired: false, dryTempC: 50, dryHours: 6, emptySpoolWeightG: 218,
                        suggestedPricePerKg: 27.99, notes: "Tighter ±0.02mm tolerance than most PLA."),
        FilamentProfile(id: "prusament-petg", brand: "Prusament", line: "PETG", material: "PETG",
                        nozzleMin: 230, nozzleMax: 250, bedMin: 80, bedMax: 85, fanMin: 50, fanMax: 80,
                        flowRatio: 0.98, maxVolumetricSpeed: 18, pressureAdvance: 0.040, softeningTempC: 75,
                        dryingRequired: true, dryTempC: 65, dryHours: 6, emptySpoolWeightG: 218,
                        suggestedPricePerKg: 29.99, notes: "Default for Prusa Core One L."),
        FilamentProfile(id: "prusament-asa", brand: "Prusament", line: "ASA", material: "ASA",
                        nozzleMin: 250, nozzleMax: 270, bedMin: 100, bedMax: 110, fanMin: 0, fanMax: 30,
                        flowRatio: 0.96, maxVolumetricSpeed: 11, pressureAdvance: 0.045, softeningTempC: 100,
                        dryingRequired: true, dryTempC: 85, dryHours: 8, emptySpoolWeightG: 218,
                        suggestedPricePerKg: 34.99, notes: "Enclosed printer recommended."),
        FilamentProfile(id: "prusament-pctg", brand: "Prusament", line: "PCTG", material: "PCTG",
                        nozzleMin: 250, nozzleMax: 270, bedMin: 80, bedMax: 90, fanMin: 30, fanMax: 70,
                        flowRatio: 0.97, maxVolumetricSpeed: 14, pressureAdvance: 0.045, softeningTempC: 80,
                        dryingRequired: true, dryTempC: 70, dryHours: 6, emptySpoolWeightG: 218,
                        suggestedPricePerKg: 39.99, notes: "Stiffer + more impact-resistant than PETG."),

        // ── Polymaker ──────────────────────────────────────────────
        FilamentProfile(id: "polymaker-polyterra-pla", brand: "Polymaker", line: "PolyTerra PLA", material: "PLA",
                        nozzleMin: 190, nozzleMax: 230, bedMin: 25, bedMax: 60, fanMin: 100, fanMax: 100,
                        flowRatio: 0.96, maxVolumetricSpeed: 14, pressureAdvance: 0.030, softeningTempC: 55,
                        dryingRequired: false, dryTempC: 45, dryHours: 6, emptySpoolWeightG: 180,
                        suggestedPricePerKg: 22.99, notes: "Cardboard spool; matte finish."),
        FilamentProfile(id: "polymaker-polylite-pla-pro", brand: "Polymaker", line: "PolyLite PLA Pro", material: "PLA",
                        nozzleMin: 210, nozzleMax: 230, bedMin: 25, bedMax: 60, fanMin: 100, fanMax: 100,
                        flowRatio: 1.00, maxVolumetricSpeed: 18, pressureAdvance: 0.030, softeningTempC: 60,
                        dryingRequired: false, dryTempC: 55, dryHours: 6, emptySpoolWeightG: 218,
                        suggestedPricePerKg: 26.99, notes: "Tougher tensile than basic PLA."),
        FilamentProfile(id: "polymaker-polylite-petg", brand: "Polymaker", line: "PolyLite PETG", material: "PETG",
                        nozzleMin: 230, nozzleMax: 250, bedMin: 70, bedMax: 80, fanMin: 50, fanMax: 100,
                        flowRatio: 0.96, maxVolumetricSpeed: 18, pressureAdvance: 0.045, softeningTempC: 75,
                        dryingRequired: true, dryTempC: 65, dryHours: 6, emptySpoolWeightG: 218,
                        suggestedPricePerKg: 24.99, notes: "Standard PETG; mostly transparent."),
        FilamentProfile(id: "polymaker-pa612-cf15", brand: "Polymaker", line: "Fiberon PA612-CF15", material: "PA612-CF",
                        nozzleMin: 280, nozzleMax: 300, bedMin: 90, bedMax: 100, fanMin: 0, fanMax: 50,
                        flowRatio: 0.92, maxVolumetricSpeed: 7, pressureAdvance: 0.060, softeningTempC: 200,
                        dryingRequired: true, dryTempC: 90, dryHours: 12, emptySpoolWeightG: 220,
                        suggestedPricePerKg: 79.99, notes: "Engineering nylon with 15% carbon fiber. Hardened nozzle."),

        // ── Overture ───────────────────────────────────────────────
        FilamentProfile(id: "overture-pla", brand: "Overture", line: "PLA", material: "PLA",
                        nozzleMin: 200, nozzleMax: 230, bedMin: 25, bedMax: 60, fanMin: 100, fanMax: 100,
                        flowRatio: 0.97, maxVolumetricSpeed: 14, pressureAdvance: 0.030, softeningTempC: 55,
                        dryingRequired: false, dryTempC: 45, dryHours: 6, emptySpoolWeightG: 215,
                        suggestedPricePerKg: 19.99, notes: "Reliable budget PLA."),
        FilamentProfile(id: "overture-petg", brand: "Overture", line: "PETG", material: "PETG",
                        nozzleMin: 230, nozzleMax: 250, bedMin: 80, bedMax: 85, fanMin: 50, fanMax: 100,
                        flowRatio: 0.98, maxVolumetricSpeed: 15, pressureAdvance: 0.040, softeningTempC: 75,
                        dryingRequired: true, dryTempC: 65, dryHours: 6, emptySpoolWeightG: 215,
                        suggestedPricePerKg: 19.99, notes: "Already in your inventory."),
        FilamentProfile(id: "overture-asa", brand: "Overture", line: "ASA", material: "ASA",
                        nozzleMin: 240, nozzleMax: 260, bedMin: 90, bedMax: 100, fanMin: 0, fanMax: 30,
                        flowRatio: 0.97, maxVolumetricSpeed: 12, pressureAdvance: 0.045, softeningTempC: 95,
                        dryingRequired: true, dryTempC: 80, dryHours: 8, emptySpoolWeightG: 215,
                        suggestedPricePerKg: 26.99, notes: "Budget ASA, UV-stable."),

        // ── eSun ───────────────────────────────────────────────────
        FilamentProfile(id: "esun-pla-plus", brand: "eSun", line: "PLA+", material: "PLA",
                        nozzleMin: 205, nozzleMax: 225, bedMin: 25, bedMax: 60, fanMin: 100, fanMax: 100,
                        flowRatio: 0.98, maxVolumetricSpeed: 16, pressureAdvance: 0.030, softeningTempC: 60,
                        dryingRequired: false, dryTempC: 45, dryHours: 6, emptySpoolWeightG: 230,
                        suggestedPricePerKg: 20.99, notes: "Tougher PLA; community favorite."),
        FilamentProfile(id: "esun-petg", brand: "eSun", line: "PETG", material: "PETG",
                        nozzleMin: 230, nozzleMax: 250, bedMin: 75, bedMax: 90, fanMin: 50, fanMax: 100,
                        flowRatio: 0.97, maxVolumetricSpeed: 15, pressureAdvance: 0.045, softeningTempC: 75,
                        dryingRequired: true, dryTempC: 65, dryHours: 6, emptySpoolWeightG: 230,
                        suggestedPricePerKg: 21.99, notes: "Budget PETG."),
        FilamentProfile(id: "esun-abs-plus", brand: "eSun", line: "ABS+", material: "ABS",
                        nozzleMin: 230, nozzleMax: 260, bedMin: 90, bedMax: 110, fanMin: 0, fanMax: 30,
                        flowRatio: 0.96, maxVolumetricSpeed: 12, pressureAdvance: 0.045, softeningTempC: 100,
                        dryingRequired: true, dryTempC: 80, dryHours: 8, emptySpoolWeightG: 230,
                        suggestedPricePerKg: 23.99, notes: "Less warping than vanilla ABS."),

        // ── Hatchbox ───────────────────────────────────────────────
        FilamentProfile(id: "hatchbox-pla", brand: "Hatchbox", line: "PLA", material: "PLA",
                        nozzleMin: 195, nozzleMax: 220, bedMin: 25, bedMax: 60, fanMin: 100, fanMax: 100,
                        flowRatio: 0.97, maxVolumetricSpeed: 14, pressureAdvance: 0.030, softeningTempC: 55,
                        dryingRequired: false, dryTempC: 45, dryHours: 6, emptySpoolWeightG: 240,
                        suggestedPricePerKg: 22.99, notes: "Classic US-stocked PLA."),

        // ── Sunlu ──────────────────────────────────────────────────
        FilamentProfile(id: "sunlu-pla-plus", brand: "Sunlu", line: "PLA+", material: "PLA",
                        nozzleMin: 200, nozzleMax: 230, bedMin: 50, bedMax: 65, fanMin: 70, fanMax: 100,
                        flowRatio: 0.98, maxVolumetricSpeed: 14, pressureAdvance: 0.030, softeningTempC: 55,
                        dryingRequired: false, dryTempC: 45, dryHours: 6, emptySpoolWeightG: 220,
                        suggestedPricePerKg: 16.99, notes: "Budget PLA+; widely available."),
    ]

    /// Convert a profile to a fresh FilamentModel ready to insert. Caller fills in name/color.
    static func makeSpool(from profile: FilamentProfile, colorHex: String = "#888888", spoolName: String? = nil) -> FilamentModel {
        let f = FilamentModel(
            name: spoolName ?? profile.line,
            brand: profile.brand,
            type: profile.material,
            colorHex: colorHex
        )
        f.weightG = 1000
        f.remainingG = 1000
        f.pricePerKg = profile.suggestedPricePerKg
        f.nozzleTempMin = profile.nozzleMin; f.nozzleTempMax = profile.nozzleMax
        f.bedTempMin = profile.bedMin; f.bedTempMax = profile.bedMax
        f.fanMinPct = profile.fanMin; f.fanMaxPct = profile.fanMax
        f.flowRatio = profile.flowRatio
        f.maxVolumetricSpeed = profile.maxVolumetricSpeed
        f.pressureAdvance = profile.pressureAdvance
        f.softeningTempC = profile.softeningTempC
        f.emptySpoolWeightG = profile.emptySpoolWeightG
        f.dryingRequired = profile.dryingRequired
        f.dryTemp = profile.dryTempC
        f.dryHours = profile.dryHours
        f.notes = profile.notes
        return f
    }
}
