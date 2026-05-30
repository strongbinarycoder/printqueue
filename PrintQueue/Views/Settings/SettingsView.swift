import SwiftUI

struct SettingsView: View {
    @Bindable var settings: AppSettings
    @Environment(PrinterStore.self) private var printer

    @State private var testingLink = false
    @State private var testingConnect = false
    @State private var linkResult: String?
    @State private var connectResult: String?
    @State private var showCurrencyPicker = false
    private let currencies = ["USD", "EUR", "GBP", "CAD", "AUD"]

    var body: some View {
        Form {
            Section {
                TextField("Printer IP", text: $settings.printerIp)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                SecureField("PrusaLink API Key", text: $settings.prusaLinkApiKey)
                Stepper("Poll every \(settings.pollIntervalPrinting)s while printing", value: $settings.pollIntervalPrinting, in: 5...300, step: 5)
                Stepper("Poll every \(settings.pollIntervalIdle)s while idle", value: $settings.pollIntervalIdle, in: 10...600, step: 10)
                Button {
                    Task { await testPrusaLink() }
                } label: {
                    HStack {
                        Label(testingLink ? "Testing..." : "Test PrusaLink", systemImage: "wifi")
                        Spacer()
                        if testingLink { ProgressView() }
                    }
                }
                .disabled(testingLink || settings.printerIp.isEmpty || settings.prusaLinkApiKey.isEmpty)
                if let r = linkResult {
                    Text(r).font(Mono.regular(10)).foregroundStyle(r.hasPrefix("OK") ? Theme.green : Theme.red)
                }
                Toggle("Auto-track active prints", isOn: $settings.autoSyncEnabled)
            } header: {
                Text("PrusaLink (Local Network)")
            } footer: {
                Text("Find the API key on the printer LCD: Settings → Network → PrusaLink. The first poll triggers an iOS local network permission prompt — accept it. With auto-track on, a print the printer starts that isn't already on your board is added as a Printing card automatically.")
            }

            Section {
                Toggle("Enable cloud features", isOn: $settings.prusaConnectEnabled)
                SecureField("Prusa Connect API Key", text: $settings.prusaConnectApiKey)
                Toggle("Mobile API (experimental)", isOn: $settings.mobileApiEnabled)
                Button {
                    Task { await testPrusaConnect() }
                } label: {
                    HStack {
                        Label(testingConnect ? "Testing..." : "Test Prusa Connect", systemImage: "icloud")
                        Spacer()
                        if testingConnect { ProgressView() }
                    }
                }
                .disabled(testingConnect || settings.prusaConnectApiKey.isEmpty)
                if let r = connectResult {
                    Text(r).font(Mono.regular(10)).foregroundStyle(r.hasPrefix("OK") ? Theme.green : Theme.red)
                }
            } header: {
                Text("Prusa Connect (Cloud)")
            } footer: {
                Text("From connect.prusa3d.com → your printer → Settings → API keys. Used for remote gcode uploads from anywhere on the internet.")
            }

            Section {
                Toggle("Enable RTSP stream", isOn: $settings.rtspEnabled)
                if settings.rtspEnabled {
                    HStack { Text("Host"); Spacer(); TextField("192.168.1.42", text: $settings.rtspHost).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled().multilineTextAlignment(.trailing) }
                    HStack { Text("Port"); Spacer(); TextField("8554", value: $settings.rtspPort, format: .number).keyboardType(.numberPad).multilineTextAlignment(.trailing) }
                    HStack { Text("Path"); Spacer(); TextField("stream", text: $settings.rtspPath).textInputAutocapitalization(.never).autocorrectionDisabled().multilineTextAlignment(.trailing) }
                    HStack { Text("Username"); Spacer(); TextField("optional", text: $settings.rtspUsername).textInputAutocapitalization(.never).autocorrectionDisabled().multilineTextAlignment(.trailing) }
                    HStack { Text("Password"); Spacer(); SecureField("optional", text: $settings.rtspPassword).multilineTextAlignment(.trailing) }
                    if let url = settings.rtspURL {
                        HStack {
                            Text("URL").foregroundStyle(.secondary)
                            Spacer()
                            Text(url.absoluteString).font(Mono.regular(10)).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                        }
                        Button {
                            UIPasteboard.general.string = url.absoluteString
                        } label: {
                            Label("Copy stream URL", systemImage: "doc.on.doc")
                        }
                    }
                }
            } header: {
                Text("Camera Buddy3D RTSP")
            } footer: {
                Text("Enable RTSP on the camera via Prusa Connect → Camera Settings → Local stream. The host is the camera IP shown on that screen (default port 8554). Install VLC for iOS to view the stream — PrintQueue will open it via x-callback.")
            }

            Section {
                HStack {
                    Text("Electricity rate")
                    Spacer()
                    TextField("$/kWh", value: $settings.electricityRate, format: .number.precision(.fractionLength(0...4)))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }
                HStack { Text("Printer wattage"); Spacer(); TextField("W", value: $settings.printerWattage, format: .number).keyboardType(.numberPad).multilineTextAlignment(.trailing) }
                HStack { Text("Default labor rate"); Spacer(); TextField("$/h", value: $settings.defaultLaborRate, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                HStack { Text("Failure markup"); Spacer(); TextField("%", value: $settings.failureRatePercent, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                HStack { Text("Depreciation"); Spacer(); TextField("$/h", value: $settings.wearDepreciation, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                Picker("Currency", selection: $settings.currency) {
                    ForEach(currencies, id: \.self) { Text($0).tag($0) }
                }
            } header: {
                Text("Cost Defaults")
            } footer: {
                Text("Enter your electricity rate in $/kWh - it's printed on your utility bill. Printer wattage for a Core One L is roughly 120-200 W average while printing.")
            }

            Section {
                Text("Data persists locally and syncs across iPhone + iPad + Mac via iCloud (CloudKit) when signed into the same Apple ID.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Sync")
            }

            Section {
                Text("PrintQueue v2 · for Prusa Core One L")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func testPrusaLink() async {
        testingLink = true
        defer { testingLink = false }
        switch await printer.testPrusaLink(settings: settings) {
        case .success(let v):
            let name = v.hostname ?? v.text ?? "connected"
            linkResult = v.displayVersion.map { "OK · \(name) · fw \($0)" } ?? "OK · \(name)"
            printer.start(settings: settings)
        case .failure(let e):
            linkResult = "ERR · \(e.localizedDescription)"
        }
    }

    private func testPrusaConnect() async {
        testingConnect = true
        defer { testingConnect = false }
        switch await printer.testPrusaConnect(settings: settings) {
        case .success(let d):
            let summary = (d["text"] as? String) ?? (d["version"] as? String) ?? "connected"
            connectResult = "OK · \(summary)"
        case .failure(let e):
            connectResult = "ERR · \(e.localizedDescription)"
        }
    }
}
