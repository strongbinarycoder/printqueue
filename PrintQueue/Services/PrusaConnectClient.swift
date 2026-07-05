import Foundation

enum PrusaConnectError: LocalizedError {
    case missingKey
    case http(Int, String)
    case transport(String)
    var errorDescription: String? {
        switch self {
        case .missingKey: return "Set Prusa Connect API key in Settings."
        case .http(let c, let m): return "HTTP \(c): \(m)"
        case .transport(let s): return s
        }
    }
}

actor PrusaConnectClient {
    private let session: URLSession
    private let base = URL(string: "https://connect.prusa3d.com")!

    init() {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 30
        cfg.timeoutIntervalForResource = 60
        self.session = URLSession(configuration: cfg)
    }

    func version(apiKey: String) async throws -> [String: Any] {
        guard !apiKey.isEmpty else { throw PrusaConnectError.missingKey }
        var req = URLRequest(url: base.appendingPathComponent("/api/version"))
        req.setValue(apiKey, forHTTPHeaderField: "X-Api-Key")
        do {
            let (data, resp) = try await session.data(for: req)
            guard let http = resp as? HTTPURLResponse else { throw PrusaConnectError.transport("No response") }
            if !(200 ..< 300).contains(http.statusCode) {
                let s = String(data: data, encoding: .utf8) ?? ""
                throw PrusaConnectError.http(http.statusCode, s)
            }
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
            return json
        } catch let e as PrusaConnectError { throw e }
        catch { throw PrusaConnectError.transport(error.localizedDescription) }
    }

    /// Upload a gcode/bgcode file to Prusa Connect via the OctoPrint-compatible endpoint.
    func uploadFile(_ fileURL: URL, apiKey: String, autoPrint: Bool = false) async throws {
        guard !apiKey.isEmpty else { throw PrusaConnectError.missingKey }

        let boundary = "Boundary-\(UUID().uuidString)"
        var req = URLRequest(url: base.appendingPathComponent("/api/files/local"))
        req.httpMethod = "POST"
        req.setValue(apiKey, forHTTPHeaderField: "X-Api-Key")
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        let filename = fileURL.lastPathComponent
        let mime = "application/octet-stream"
        let fileData = try Data(contentsOf: fileURL)

        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"\(filename)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: \(mime)\r\n\r\n".data(using: .utf8)!)
        body.append(fileData)
        body.append("\r\n".data(using: .utf8)!)

        body.append("--\(boundary)\r\nContent-Disposition: form-data; name=\"select\"\r\n\r\ntrue\r\n".data(using: .utf8)!)
        body.append("--\(boundary)\r\nContent-Disposition: form-data; name=\"print\"\r\n\r\n\(autoPrint ? "true" : "false")\r\n".data(using: .utf8)!)
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)

        do {
            let (data, resp) = try await session.upload(for: req, from: body)
            guard let http = resp as? HTTPURLResponse else { throw PrusaConnectError.transport("No response") }
            if !(200 ..< 300).contains(http.statusCode) {
                let s = String(data: data, encoding: .utf8) ?? ""
                throw PrusaConnectError.http(http.statusCode, s)
            }
        } catch let e as PrusaConnectError { throw e }
        catch { throw PrusaConnectError.transport(error.localizedDescription) }
    }
}
