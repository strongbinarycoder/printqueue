import Foundation
import SwiftUI

@MainActor
@Observable
final class PrinterStore {
    private let client = PrusaLinkClient()
    private let connect = PrusaConnectClient()

    var status: PrusaLinkStatus?
    var job: PrusaLinkJobInfo?
    var storage: PrusaLinkStorageList?
    var cameraImageData: Data?
    var lastSnapAt: Date?
    var lastError: String?
    var isLoading: Bool = false

    private var pollTask: Task<Void, Never>?
    private var snapTask: Task<Void, Never>?

    var isConnected: Bool { status?.printer != nil && lastError == nil }
    var state: String { status?.printer?.state ?? "OFFLINE" }
    var isPrinting: Bool { state == "PRINTING" || state == "PAUSED" }

    func start(settings: AppSettings) {
        stop()
        guard !settings.printerIp.isEmpty, !settings.prusaLinkApiKey.isEmpty else { return }
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.pollOnce(settings: settings)
                let interval = (self?.isPrinting ?? false) ? settings.pollIntervalPrinting : settings.pollIntervalIdle
                try? await Task.sleep(nanoseconds: UInt64(max(5, interval)) * 1_000_000_000)
            }
        }
        snapTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refreshCamera(settings: settings)
                let interval = (self?.isPrinting ?? false) ? 30 : 90
                try? await Task.sleep(nanoseconds: UInt64(interval) * 1_000_000_000)
            }
        }
    }

    func stop() {
        pollTask?.cancel(); pollTask = nil
        snapTask?.cancel(); snapTask = nil
    }

    func pollOnce(settings: AppSettings) async {
        do {
            let s = try await client.status(settings: settings)
            self.status = s
            self.lastError = nil
            if s.printer?.state == "PRINTING" || s.printer?.state == "PAUSED" {
                // Keep the last job on a transient error; clear it on an explicit 204 (no job).
                self.job = (try? await client.job(settings: settings)) ?? self.job
            } else {
                self.job = nil
            }
            if storage == nil {
                if let st = try? await client.storage(settings: settings) { self.storage = st }
            }
        } catch {
            self.lastError = error.localizedDescription
            self.status = nil
            self.job = nil
        }
    }

    func refreshCamera(settings: AppSettings) async {
        do {
            let data = try await client.cameraSnapshot(settings: settings)
            self.cameraImageData = data
            self.lastSnapAt = Date()
        } catch {
            // silent — camera optional
        }
    }

    func testPrusaLink(settings: AppSettings) async -> Result<PrusaLinkVersion, Error> {
        do { return .success(try await client.version(settings: settings)) }
        catch { return .failure(error) }
    }

    /// Fetches the printer's print-file list for the import flow.
    func listFiles(settings: AppSettings) async -> Result<[PrusaLinkFileNode], Error> {
        do { return .success(try await client.files(settings: settings)) }
        catch { return .failure(error) }
    }

    /// Fetches a file thumbnail PNG (nil on failure).
    func fetchThumbnail(path: String, settings: AppSettings) async -> Data? {
        await client.thumbnail(path: path, settings: settings)
    }

    /// Downloads a file and extracts filament grams from its bgcode metadata (nil if unavailable,
    /// e.g. the file is currently printing so the download is blocked).
    func fetchFilamentGrams(path: String, settings: AppSettings) async -> Double? {
        await client.filamentGrams(path: path, settings: settings)
    }

    /// Downloads a file and extracts full filament details (vendor/type/color/cost/grams) from the
    /// bgcode. Nil if the file can't be downloaded (e.g. it's currently printing).
    func fetchFilamentInfo(path: String, settings: AppSettings) async -> BGCodeFilament? {
        await client.filamentInfo(path: path, settings: settings)
    }

    func testPrusaConnect(settings: AppSettings) async -> Result<[String: Any], Error> {
        do { return .success(try await connect.version(apiKey: settings.prusaConnectApiKey)) }
        catch { return .failure(error) }
    }

    func uploadToCloud(fileURL: URL, autoPrint: Bool, settings: AppSettings) async throws {
        try await connect.uploadFile(fileURL, apiKey: settings.prusaConnectApiKey, autoPrint: autoPrint)
    }

    func pause(settings: AppSettings) async throws {
        guard let id = job?.id ?? status?.job?.id else { throw PrusaLinkError.missingConfig }
        try await client.pause(jobId: id, settings: settings)
        await pollOnce(settings: settings)
    }
    func resume(settings: AppSettings) async throws {
        guard let id = job?.id ?? status?.job?.id else { throw PrusaLinkError.missingConfig }
        try await client.resume(jobId: id, settings: settings)
        await pollOnce(settings: settings)
    }
    func stopPrint(settings: AppSettings) async throws {
        guard let id = job?.id ?? status?.job?.id else { throw PrusaLinkError.missingConfig }
        try await client.stop(jobId: id, settings: settings)
        await pollOnce(settings: settings)
    }
}
