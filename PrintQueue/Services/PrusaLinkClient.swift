import Foundation

// MARK: - Response shapes

struct PrusaLinkStatus: Codable, Equatable {
    struct Printer: Codable, Equatable {
        var state: String
        var temp_nozzle: Double?
        var target_nozzle: Double?
        var temp_bed: Double?
        var target_bed: Double?
        var axis_z: Double?
        var flow: Double?
        var speed: Double?
        var fan_print: Double?
    }
    struct Job: Codable, Equatable {
        var id: Int?
        var progress: Double?
        var time_remaining: Double?
        var time_printing: Double?
        var filament_used_g: Double?
    }
    var printer: Printer?
    var job: Job?
}

struct PrusaLinkJobInfo: Codable {
    struct FileRef: Codable {
        var name: String?
        var display_name: String?
        var size: Int64?
        var m_timestamp: Int?
    }
    var id: Int?
    var state: String?
    var progress: Double?
    var time_remaining: Double?
    var time_printing: Double?
    var file: FileRef?
}

struct PrusaLinkStorageList: Codable {
    struct Storage: Codable {
        var name: String?
        var type: String?
        var path: String?
        var free_space: Int64?
        var total_space: Int64?
        var available: Bool?
        var read_only: Bool?
    }
    var storage_list: [Storage]
}

// File listing. Shape verified against a Core One L at /api/v1/files/usb:
// a FOLDER node whose `children` are PRINT_FILE / FOLDER nodes.
struct PrusaLinkFileRefs: Codable, Equatable {
    var icon: String?
    var thumbnail: String?
    var download: String?
}

struct PrusaLinkFileNode: Codable, Equatable, Identifiable {
    var name: String
    var display_name: String?
    var type: String? // "FOLDER" or "PRINT_FILE"
    var m_timestamp: Int?
    var size: Int64?
    var ro: Bool?
    var refs: PrusaLinkFileRefs?
    var children: [PrusaLinkFileNode]?

    var id: String { name }
    var isPrintFile: Bool { type == "PRINT_FILE" }
    var isFolder: Bool { type == "FOLDER" }
    /// Best display string: slicer display_name if present, else the short 8.3 name.
    var label: String { display_name ?? name }
}

struct PrusaLinkVersion: Codable {
    var api: String?
    var version: String?
    var text: String?
    var hostname: String?
    // Core One L firmware reports these instead of `version`.
    var server: String?
    var firmware: String?
    var printer: String?

    /// Best human-readable build string from whichever fields the firmware populated.
    var displayVersion: String? { firmware ?? server ?? version }
}

// MARK: - Client

enum PrusaLinkError: LocalizedError {
    case missingConfig
    case http(Int)
    case decode(String)
    case transport(String)
    var errorDescription: String? {
        switch self {
        case .missingConfig: return "Set printer IP and API key in Settings."
        case .http(let c): return "HTTP \(c)"
        case .decode(let s): return "Decode error: \(s)"
        case .transport(let s): return s
        }
    }
}

actor PrusaLinkClient {
    private let session: URLSession
    /// Separate session for file downloads: print files are ~1 MB+, so the polling session's
    /// short 8s/12s timeouts (tuned for tiny status responses) would always time out.
    private let downloadSession: URLSession

    init() {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 8
        cfg.timeoutIntervalForResource = 12
        cfg.waitsForConnectivity = false
        self.session = URLSession(configuration: cfg)

        let dl = URLSessionConfiguration.ephemeral
        dl.timeoutIntervalForRequest = 30
        dl.timeoutIntervalForResource = 120
        dl.waitsForConnectivity = false
        self.downloadSession = URLSession(configuration: dl)
    }

    private func baseURL(_ s: AppSettings) throws -> URL {
        guard !s.printerIp.isEmpty else { throw PrusaLinkError.missingConfig }
        let host = s.printerIp
        let urlString = host.contains("://") ? host : "http://\(host)"
        guard let u = URL(string: urlString) else { throw PrusaLinkError.missingConfig }
        return u
    }

    private func get<T: Decodable>(_ path: String, settings: AppSettings, type: T.Type) async throws -> T {
        let base = try baseURL(settings)
        guard let url = URL(string: path, relativeTo: base) else { throw PrusaLinkError.missingConfig }
        var req = URLRequest(url: url)
        req.setValue(settings.prusaLinkApiKey, forHTTPHeaderField: "X-Api-Key")
        do {
            let (data, resp) = try await session.data(for: req)
            if let http = resp as? HTTPURLResponse, !(200 ..< 300).contains(http.statusCode) {
                throw PrusaLinkError.http(http.statusCode)
            }
            do { return try JSONDecoder().decode(T.self, from: data) }
            catch { throw PrusaLinkError.decode(String(describing: error)) }
        } catch let e as PrusaLinkError { throw e }
        catch { throw PrusaLinkError.transport(error.localizedDescription) }
    }

    /// Like `get`, but returns nil for an HTTP 204 / empty body. PrusaLink answers `/api/v1/job`
    /// with 204 No Content when no job is active, which would otherwise surface as a decode error.
    private func getOptional<T: Decodable>(_ path: String, settings: AppSettings, type: T.Type) async throws -> T? {
        let base = try baseURL(settings)
        guard let url = URL(string: path, relativeTo: base) else { throw PrusaLinkError.missingConfig }
        var req = URLRequest(url: url)
        req.setValue(settings.prusaLinkApiKey, forHTTPHeaderField: "X-Api-Key")
        do {
            let (data, resp) = try await session.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if code == 204 || data.isEmpty { return nil }
            if !(200 ..< 300).contains(code) { throw PrusaLinkError.http(code) }
            do { return try JSONDecoder().decode(T.self, from: data) }
            catch { throw PrusaLinkError.decode(String(describing: error)) }
        } catch let e as PrusaLinkError { throw e }
        catch { throw PrusaLinkError.transport(error.localizedDescription) }
    }

    private func action(_ path: String, method: String, settings: AppSettings) async throws {
        let base = try baseURL(settings)
        guard let url = URL(string: path, relativeTo: base) else { throw PrusaLinkError.missingConfig }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue(settings.prusaLinkApiKey, forHTTPHeaderField: "X-Api-Key")
        do {
            let (_, resp) = try await session.data(for: req)
            if let http = resp as? HTTPURLResponse, !(200 ..< 300).contains(http.statusCode) {
                throw PrusaLinkError.http(http.statusCode)
            }
        } catch let e as PrusaLinkError { throw e }
        catch { throw PrusaLinkError.transport(error.localizedDescription) }
    }

    func version(settings: AppSettings) async throws -> PrusaLinkVersion {
        try await get("/api/version", settings: settings, type: PrusaLinkVersion.self)
    }

    func status(settings: AppSettings) async throws -> PrusaLinkStatus {
        try await get("/api/v1/status", settings: settings, type: PrusaLinkStatus.self)
    }

    func job(settings: AppSettings) async throws -> PrusaLinkJobInfo? {
        try await getOptional("/api/v1/job", settings: settings, type: PrusaLinkJobInfo.self)
    }

    func storage(settings: AppSettings) async throws -> PrusaLinkStorageList {
        try await get("/api/v1/storage", settings: settings, type: PrusaLinkStorageList.self)
    }

    /// Lists print files on the given storage (default "usb"). Returns the flat list of
    /// PRINT_FILE nodes found at the top level (Prusa stores sliced files in the root).
    func files(settings: AppSettings, storage: String = "usb") async throws -> [PrusaLinkFileNode] {
        let root = try await get("/api/v1/files/\(storage)", settings: settings, type: PrusaLinkFileNode.self)
        return (root.children ?? []).filter { $0.isPrintFile }
    }

    /// Result of a file download attempt, with a reason on failure for diagnostics.
    enum DownloadResult {
        case ok(Data)
        case failed(String)
    }

    /// Downloads a print file's raw bytes (from refs.download, e.g. "/usb/NAME.BGC"). Note:
    /// PrusaLink returns 404 for the download path while that file is PRINTING or PAUSED (firmware
    /// policy), so this only succeeds for idle files. Uses a long per-request timeout since print
    /// files are ~1 MB+, unlike the small polling responses on the shared 8s-timeout session.
    func download(path: String, settings: AppSettings) async -> DownloadResult {
        guard let base = try? baseURL(settings), let url = URL(string: path, relativeTo: base) else {
            return .failed("bad-url")
        }
        var req = URLRequest(url: url)
        req.setValue(settings.prusaLinkApiKey, forHTTPHeaderField: "X-Api-Key")
        do {
            let (data, resp) = try await downloadSession.data(for: req)
            guard let http = resp as? HTTPURLResponse else { return .failed("no-http") }
            guard (200 ..< 300).contains(http.statusCode) else { return .failed("http-\(http.statusCode)") }
            return .ok(data)
        } catch {
            return .failed("err-\(error.localizedDescription)")
        }
    }

    /// Downloads a print file and extracts its estimated filament grams from the bgcode metadata.
    func filamentGrams(path: String, settings: AppSettings) async -> Double? {
        guard case .ok(let data) = await download(path: path, settings: settings) else { return nil }
        return BGCodeMetadata.filamentGrams(from: data)
    }

    /// Downloads a print file and extracts full filament details (vendor/type/color/cost/grams)
    /// from the bgcode metadata. Returns nil if the file can't be downloaded (e.g. it's printing).
    func filamentInfo(path: String, settings: AppSettings) async -> BGCodeFilament? {
        guard case .ok(let data) = await download(path: path, settings: settings) else { return nil }
        return BGCodeMetadata.filament(from: data)
    }

    /// Downloads a file's thumbnail PNG (from refs.thumbnail). Returns nil on any failure.
    func thumbnail(path: String, settings: AppSettings) async -> Data? {
        guard let base = try? baseURL(settings), let url = URL(string: path, relativeTo: base) else { return nil }
        var req = URLRequest(url: url)
        req.setValue(settings.prusaLinkApiKey, forHTTPHeaderField: "X-Api-Key")
        guard let (data, resp) = try? await session.data(for: req),
              let http = resp as? HTTPURLResponse, (200 ..< 300).contains(http.statusCode) else { return nil }
        return data
    }

    func cameraSnapshot(settings: AppSettings) async throws -> Data {
        let base = try baseURL(settings)
        guard let url = URL(string: "/api/v1/cameras/snap", relativeTo: base) else { throw PrusaLinkError.missingConfig }
        var req = URLRequest(url: url)
        req.setValue(settings.prusaLinkApiKey, forHTTPHeaderField: "X-Api-Key")
        let (data, resp) = try await session.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200 ..< 300).contains(http.statusCode) {
            throw PrusaLinkError.http(http.statusCode)
        }
        return data
    }

    func pause(jobId: Int, settings: AppSettings) async throws { try await action("/api/v1/job/\(jobId)/pause", method: "PUT", settings: settings) }
    func resume(jobId: Int, settings: AppSettings) async throws { try await action("/api/v1/job/\(jobId)/resume", method: "PUT", settings: settings) }
    func stop(jobId: Int, settings: AppSettings) async throws { try await action("/api/v1/job/\(jobId)", method: "DELETE", settings: settings) }
}
