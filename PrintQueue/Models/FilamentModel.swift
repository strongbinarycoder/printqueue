import Foundation
import SwiftData

@Model
final class FilamentModel {
    // No .unique: CloudKit-backed SwiftData rejects unique constraints. UUID ids are unique by construction.
    var id: String = UUID().uuidString
    var name: String = ""
    var brand: String = ""
    var type: String = "PLA"
    var colorHex: String = "#888888"
    var weightG: Double = 1000
    var remainingG: Double = 1000
    var pricePerKg: Double = 25
    var purchaseDate: Date?
    var lotNumber: String?
    var dryingRequired: Bool = false
    var dryTemp: Int = 65
    var dryHours: Int = 6
    var nozzleTempMin: Int = 215
    var nozzleTempMax: Int = 225
    var bedTempMin: Int = 55
    var bedTempMax: Int = 60
    var diameterMm: Double = 1.75
    var lengthM: Double?
    var notes: String = ""

    // Slicer calibration (borrowed from 3dfilamentprofiles.com schema)
    var flowRatio: Double = 1.0                // typical 0.92–1.05
    var maxVolumetricSpeed: Double = 0         // mm³/s, 0 = unset
    var pressureAdvance: Double = 0            // K-value, 0 = unset
    var softeningTempC: Int = 0                // °C, 0 = unset
    var fanMinPct: Int = 0                     // % cooling fan minimum
    var fanMaxPct: Int = 100                   // % cooling fan maximum
    var transmissionDistance: Double = 0       // TD rating, 0 = unrated; higher = more translucent
    var emptySpoolWeightG: Double = 218        // tare weight; overrides default 218g

    // OpenPrintTag data (flattened to avoid nested @Model complexity)
    var hasOPT: Bool = false
    var optMaterialClass: String = "FFF"
    var optMaterialType: Int = 1
    var optColorHex: String = ""
    var optNominalWeightG: Double = 1000
    var optContainerWeightG: Double = 218
    var optConsumedWeightG: Double = 0
    var optDiameter: Double = 1.75
    var optLengthM: Double = 0
    var optNozzleTempMin: Int = 215
    var optNozzleTempMax: Int = 225
    var optBedTempMin: Int = 55
    var optBedTempMax: Int = 60
    var optVendorId: String = ""
    var optBatchId: String = ""
    var optUuid: String = ""
    var optLastUpdated: Date?
    var optTags: [String] = []

    init(id: String = UUID().uuidString, name: String, brand: String, type: String, colorHex: String) {
        self.id = id
        self.name = name
        self.brand = brand
        self.type = type
        self.colorHex = colorHex
    }

    var remainingPct: Double { weightG > 0 ? (remainingG / weightG) * 100 : 0 }
}
