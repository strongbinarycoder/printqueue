import Foundation
import SwiftData

@Model
final class AppSettings {
    // No .unique: CloudKit-backed SwiftData rejects unique constraints. The singleton is enforced
    // in-app by always reading settingsArr.first and seeding one row when none exists.
    var id: String = "default"

    // PrusaLink (local)
    var printerIp: String = ""
    var prusaLinkApiKey: String = ""
    var pollIntervalPrinting: Int = 10
    var pollIntervalIdle: Int = 30

    // When on, a print the printer starts that isn't already on the board is auto-added as a
    // Printing card (and a matching Queued card is promoted). On by default so the board mirrors
    // the printer; turn off to manage the queue purely by hand.
    var autoSyncEnabled: Bool = true

    // Prusa Connect (cloud)
    var prusaConnectApiKey: String = ""
    var prusaConnectEnabled: Bool = false
    var mobileApiEnabled: Bool = false

    // RTSP camera (Prusa Camera Buddy3D live stream)
    var rtspEnabled: Bool = false
    var rtspHost: String = ""              // e.g. 192.168.1.42 or buddy3d.local
    var rtspPort: Int = 8554
    var rtspPath: String = "stream"        // path after the slash; Buddy3D default is "stream"
    var rtspUsername: String = ""
    var rtspPassword: String = ""

    // Cost defaults. Users enter their own electricity rate in Settings (it's on every utility bill).
    var electricityRate: Double = 0.17                 // ~US residential average $/kWh; override in Settings
    var printerWattage: Double = 200
    var defaultLaborRate: Double = 0
    var failureRatePercent: Double = 5
    var wearDepreciation: Double = 0

    // Display
    var currency: String = "USD"

    init() {}

    /// Builds the RTSP stream URL from the configured host/port/path/credentials.
    /// Returns nil if RTSP is not configured.
    var rtspURL: URL? {
        guard rtspEnabled, !rtspHost.isEmpty else { return nil }
        var comp = URLComponents()
        comp.scheme = "rtsp"
        comp.host = rtspHost
        comp.port = rtspPort
        comp.path = rtspPath.hasPrefix("/") ? rtspPath : "/\(rtspPath)"
        if !rtspUsername.isEmpty {
            comp.user = rtspUsername
            if !rtspPassword.isEmpty { comp.password = rtspPassword }
        }
        return comp.url
    }

    /// Builds the VLC-for-iOS x-callback URL that opens the stream in VLC app.
    /// VLC for iOS registers: vlc-x-callback://x-callback-url/stream?url=<encoded RTSP URL>
    var vlcCallbackURL: URL? {
        guard let rtsp = rtspURL else { return nil }
        var comp = URLComponents()
        comp.scheme = "vlc-x-callback"
        comp.host = "x-callback-url"
        comp.path = "/stream"
        comp.queryItems = [URLQueryItem(name: "url", value: rtsp.absoluteString)]
        return comp.url
    }
}

@Model
final class HistoryEntry {
    // No .unique: CloudKit-backed SwiftData rejects unique constraints. UUID ids are unique by construction.
    var id: String = UUID().uuidString
    var projectId: String = ""
    var projectName: String = ""
    var completedAt: Date = Date()
    var filamentType: String = ""
    var gramsUsed: Double = 0
    var printMinutes: Double = 0
    var filamentCost: Double = 0
    var electricityCost: Double = 0
    var totalCost: Double = 0
    var salePrice: Double = 0
    var profit: Double = 0

    init() {}
}
