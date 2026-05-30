import Foundation
import SwiftData

/// First-run demo content. Neutral example data so a fresh install shows how the app works.
/// Replace or delete freely - none of this is required. Users add their own spools and projects.
enum Defaults {
    static func seedFilaments() -> [FilamentModel] {
        struct Seed {
            let id: String; let name: String; let brand: String; let type: String; let colorHex: String
            let weight: Double; let remaining: Double; let price: Double
            let drying: Bool; let dryT: Int; let dryH: Int
            let nT: (Int, Int); let bT: (Int, Int)
            let opt: Bool
            let optBatch: String?
            let optUuid: String?
            let optConsumed: Double
        }
        let seeds: [Seed] = [
            .init(id: "f-black", name: "Black", brand: "Generic", type: "PLA", colorHex: "#1a1a1a", weight: 1000, remaining: 1000, price: 19.99, drying: false, dryT: 50, dryH: 4, nT: (200, 220), bT: (55, 60), opt: false, optBatch: nil, optUuid: nil, optConsumed: 0),
            .init(id: "f-white", name: "White", brand: "Generic", type: "PLA", colorHex: "#f5f5f0", weight: 1000, remaining: 820, price: 19.99, drying: false, dryT: 50, dryH: 4, nT: (200, 220), bT: (55, 60), opt: false, optBatch: nil, optUuid: nil, optConsumed: 0),
            .init(id: "f-grey", name: "Slate Grey", brand: "Generic", type: "PETG", colorHex: "#5a6373", weight: 1000, remaining: 640, price: 22.99, drying: true, dryT: 65, dryH: 6, nT: (230, 250), bT: (80, 85), opt: false, optBatch: nil, optUuid: nil, optConsumed: 0),
            .init(id: "f-blue", name: "Sky Blue", brand: "Example Filament", type: "PLA", colorHex: "#3b82f6", weight: 1000, remaining: 910, price: 24.99, drying: false, dryT: 50, dryH: 4, nT: (205, 225), bT: (55, 60), opt: true, optBatch: "EX-BLU-0001", optUuid: "00000000-0000-0000-0000-000000000001", optConsumed: 90),
            .init(id: "f-red", name: "Signal Red", brand: "Example Filament", type: "PLA", colorHex: "#dc2626", weight: 1000, remaining: 1000, price: 24.99, drying: false, dryT: 50, dryH: 4, nT: (205, 225), bT: (55, 60), opt: false, optBatch: nil, optUuid: nil, optConsumed: 0),
            .init(id: "f-clear", name: "Natural / Clear", brand: "Example Filament", type: "PETG", colorHex: "#e8e8e0", weight: 1000, remaining: 180, price: 22.99, drying: true, dryT: 65, dryH: 6, nT: (230, 250), bT: (80, 85), opt: true, optBatch: "EX-NAT-0002", optUuid: "00000000-0000-0000-0000-000000000002", optConsumed: 820),
            .init(id: "f-tpu", name: "Flexible Black", brand: "Generic", type: "TPU", colorHex: "#222222", weight: 500, remaining: 500, price: 34.99, drying: true, dryT: 55, dryH: 8, nT: (220, 235), bT: (50, 60), opt: false, optBatch: nil, optUuid: nil, optConsumed: 0),
            .init(id: "f-cf", name: "PA-CF", brand: "Generic", type: "PA-CF", colorHex: "#101010", weight: 500, remaining: 500, price: 69.99, drying: true, dryT: 90, dryH: 12, nT: (280, 300), bT: (90, 100), opt: false, optBatch: nil, optUuid: nil, optConsumed: 0),
        ]
        return seeds.map { s in
            let f = FilamentModel(id: s.id, name: s.name, brand: s.brand, type: s.type, colorHex: s.colorHex)
            f.weightG = s.weight; f.remainingG = s.remaining; f.pricePerKg = s.price
            f.dryingRequired = s.drying; f.dryTemp = s.dryT; f.dryHours = s.dryH
            f.nozzleTempMin = s.nT.0; f.nozzleTempMax = s.nT.1
            f.bedTempMin = s.bT.0; f.bedTempMax = s.bT.1
            if s.opt {
                f.hasOPT = true
                f.optColorHex = String(s.colorHex.dropFirst())
                f.optNominalWeightG = s.weight
                f.optContainerWeightG = 218
                f.optConsumedWeightG = s.optConsumed
                f.optDiameter = 1.75
                f.optLengthM = 330
                f.optNozzleTempMin = s.nT.0; f.optNozzleTempMax = s.nT.1
                f.optBedTempMin = s.bT.0; f.optBedTempMax = s.bT.1
                f.optVendorId = s.brand
                f.optBatchId = s.optBatch ?? ""
                f.optUuid = s.optUuid ?? ""
                f.optLastUpdated = Date()
            }
            return f
        }
    }

    static func seedProjects() -> [ProjectModel] {
        let p1 = ProjectModel(id: "p-benchy", name: "3DBenchy", status: .done)
        p1.priority = 1
        p1.createdAt = ISO8601DateFormatter().date(from: "2026-04-10T09:00:00Z") ?? Date()
        p1.completedAt = ISO8601DateFormatter().date(from: "2026-04-10T10:00:00Z")
        p1.filamentId = "f-blue"; p1.filamentName = "Sky Blue"; p1.filamentType = "PLA"; p1.filamentColorHex = "#3b82f6"
        p1.gramsEstimate = 15; p1.printMinutes = 55; p1.actualGrams = 15; p1.actualMinutes = 58
        p1.layerHeight = 0.2; p1.walls = 2; p1.infill = 10; p1.infillPattern = "gyroid"; p1.topBottom = 4
        p1.notes = "Calibration boat. Quick first-layer and overhang check."

        let p2 = ProjectModel(id: "p-temptower", name: "Temperature Tower", status: .done)
        p2.priority = 2
        p2.createdAt = ISO8601DateFormatter().date(from: "2026-04-15T10:00:00Z") ?? Date()
        p2.completedAt = ISO8601DateFormatter().date(from: "2026-04-15T12:00:00Z")
        p2.filamentId = "f-grey"; p2.filamentName = "Slate Grey"; p2.filamentType = "PETG"; p2.filamentColorHex = "#5a6373"
        p2.gramsEstimate = 35; p2.printMinutes = 120; p2.actualGrams = 36; p2.actualMinutes = 125
        p2.layerHeight = 0.2; p2.walls = 2; p2.infill = 15; p2.infillPattern = "grid"; p2.topBottom = 4
        p2.notes = "Dialed in PETG temps before the planter print."

        let p3 = ProjectModel(id: "p-planter", name: "Voronoi Planter", status: .queued)
        p3.priority = 1
        p3.createdAt = ISO8601DateFormatter().date(from: "2026-05-10T08:00:00Z") ?? Date()
        p3.filamentId = "f-grey"; p3.filamentName = "Slate Grey"; p3.filamentType = "PETG"; p3.filamentColorHex = "#5a6373"
        p3.gramsEstimate = 240; p3.printMinutes = 720
        p3.layerHeight = 0.2; p3.walls = 3; p3.infill = 10; p3.infillPattern = "gyroid"; p3.topBottom = 5
        p3.brim = true
        p3.notes = "Decorative planter with drainage tray."

        let p4 = ProjectModel(id: "p-phonestand", name: "Adjustable Phone Stand", status: .queued)
        p4.priority = 2
        p4.createdAt = ISO8601DateFormatter().date(from: "2026-05-10T08:05:00Z") ?? Date()
        p4.filamentId = "f-black"; p4.filamentName = "Black"; p4.filamentType = "PLA"; p4.filamentColorHex = "#1a1a1a"
        p4.gramsEstimate = 60; p4.printMinutes = 210
        p4.layerHeight = 0.2; p4.walls = 3; p4.infill = 20; p4.infillPattern = "cubic"; p4.topBottom = 4
        p4.notes = "Desk phone stand, print-in-place hinge."

        let p5 = ProjectModel(id: "p-organizer", name: "Desk Organizer Tray", status: .queued)
        p5.priority = 3
        p5.createdAt = ISO8601DateFormatter().date(from: "2026-05-12T12:00:00Z") ?? Date()
        p5.filamentId = "f-white"; p5.filamentName = "White"; p5.filamentType = "PLA"; p5.filamentColorHex = "#f5f5f0"
        p5.gramsEstimate = 130; p5.printMinutes = 420
        p5.layerHeight = 0.2; p5.walls = 3; p5.infill = 15; p5.infillPattern = "lightning"; p5.topBottom = 5
        p5.brim = true
        p5.salePrice = 25
        p5.laborMinutes = 15
        p5.notes = "Example of a project sold for a profit (shows margin in Analytics)."

        let p6 = ProjectModel(id: "p-cableclips", name: "Cable Clips (x6)", status: .queued)
        p6.priority = 4
        p6.createdAt = ISO8601DateFormatter().date(from: "2026-05-13T16:00:00Z") ?? Date()
        p6.filamentId = "f-tpu"; p6.filamentName = "Flexible Black"; p6.filamentType = "TPU"; p6.filamentColorHex = "#222222"
        p6.gramsEstimate = 20; p6.printMinutes = 90
        p6.layerHeight = 0.2; p6.walls = 3; p6.infill = 100; p6.infillPattern = "gyroid"; p6.topBottom = 4
        p6.notes = "Flexible TPU clips for routing desk cables."

        return [p1, p2, p3, p4, p5, p6]
    }
}
