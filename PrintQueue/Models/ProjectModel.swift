import Foundation
import SwiftData

enum ProjectStatus: String, Codable, CaseIterable, Identifiable {
    case queued, printing, done, failed
    var id: String { rawValue }
    var label: String {
        switch self {
        case .queued: return "Queued"
        case .printing: return "Printing"
        case .done: return "Done"
        case .failed: return "Failed"
        }
    }
}

@Model
final class ProjectModel {
    // No .unique: CloudKit-backed SwiftData rejects unique constraints. UUID ids are unique by construction.
    var id: String = UUID().uuidString
    var name: String = ""
    var statusRaw: String = ProjectStatus.queued.rawValue
    var priority: Int = 5
    var createdAt: Date = Date()
    var completedAt: Date?

    // Filament reference
    var filamentId: String?
    var filamentName: String = ""
    var filamentType: String = "PLA"
    var filamentColorHex: String = "#888888"

    // Estimates
    var gramsEstimate: Double = 0
    var printMinutes: Double = 0

    // Actuals (post-print)
    var actualGrams: Double?
    var actualMinutes: Double?
    var gcodeFilename: String?

    // Slicer
    var layerHeight: Double = 0.2
    var walls: Int = 3
    var infill: Int = 20
    var infillPattern: String = "gyroid"
    var topBottom: Int = 5
    var supports: Bool = false
    var supportType: String = "organic"
    var overhangThreshold: Int = 45
    var brim: Bool = false
    var ironing: Bool = false

    // Cost / revenue
    var salePrice: Double = 0          // manual list price; used as fallback when no SaleRecords exist
    var sku: String = ""               // optional SKU to match imported sales rows to this project
    var laborMinutes: Double = 0
    var laborRate: Double = 0

    // Notes / media
    var notes: String = ""
    var photoData: [Data] = []

    init(id: String = UUID().uuidString, name: String, status: ProjectStatus = .queued) {
        self.id = id
        self.name = name
        self.statusRaw = status.rawValue
    }

    var status: ProjectStatus {
        get { ProjectStatus(rawValue: statusRaw) ?? .queued }
        set { statusRaw = newValue.rawValue }
    }

    // Effective values: prefer actuals over estimates after a print finishes
    var effectiveGrams: Double { actualGrams ?? gramsEstimate }
    var effectiveMinutes: Double { actualMinutes ?? printMinutes }
}
