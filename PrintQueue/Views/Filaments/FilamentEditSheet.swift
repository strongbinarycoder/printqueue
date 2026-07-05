import SwiftUI

struct FilamentEditSheet: View {
    @Bindable var filament: FilamentModel
    let onSave: () -> Void
    @Environment(\.dismiss) private var dismiss

    private let types = ["PLA", "PETG", "ABS", "TPU", "PA-CF", "PA612-CF", "ASA", "PC", "PVA", "HIPS"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Spool") {
                    TextField("Name", text: $filament.name)
                    TextField("Brand", text: $filament.brand)
                    Picker("Type", selection: $filament.type) {
                        ForEach(types, id: \.self) { Text($0).tag($0) }
                    }
                    ColorPicker("Color", selection: Binding(
                        get: { Color(hex: filament.colorHex) },
                        set: { filament.colorHex = $0.hex }
                    ))
                }
                Section("Weight") {
                    HStack { Text("Total"); Spacer(); TextField("g", value: $filament.weightG, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                    HStack { Text("Remaining"); Spacer(); TextField("g", value: $filament.remainingG, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                    HStack { Text("Price /kg"); Spacer(); TextField("0.00", value: $filament.pricePerKg, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                }
                Section("Temps") {
                    Stepper("Nozzle low \(filament.nozzleTempMin)°", value: $filament.nozzleTempMin, in: 150 ... 350)
                    Stepper("Nozzle high \(filament.nozzleTempMax)°", value: $filament.nozzleTempMax, in: 150 ... 350)
                    Stepper("Bed low \(filament.bedTempMin)°", value: $filament.bedTempMin, in: 0 ... 120)
                    Stepper("Bed high \(filament.bedTempMax)°", value: $filament.bedTempMax, in: 0 ... 120)
                }
                Section("Drying") {
                    Toggle("Drying required", isOn: $filament.dryingRequired)
                    if filament.dryingRequired {
                        Stepper("Temp \(filament.dryTemp)°", value: $filament.dryTemp, in: 30 ... 120)
                        Stepper("Hours \(filament.dryHours)", value: $filament.dryHours, in: 1 ... 48)
                    }
                }
                Section {
                    HStack { Text("Flow ratio"); Spacer(); TextField("1.00", value: $filament.flowRatio, format: .number.precision(.fractionLength(0 ... 3))).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                    HStack { Text("Max volumetric"); Spacer(); TextField("mm³/s", value: $filament.maxVolumetricSpeed, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                    HStack { Text("Pressure advance"); Spacer(); TextField("K", value: $filament.pressureAdvance, format: .number.precision(.fractionLength(0 ... 4))).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                    Stepper("Fan min \(filament.fanMinPct)%", value: $filament.fanMinPct, in: 0 ... 100, step: 5)
                    Stepper("Fan max \(filament.fanMaxPct)%", value: $filament.fanMaxPct, in: 0 ... 100, step: 5)
                    Stepper("Softening temp \(filament.softeningTempC)°", value: $filament.softeningTempC, in: 0 ... 250, step: 1)
                    HStack { Text("Transmission distance"); Spacer(); TextField("TD", value: $filament.transmissionDistance, format: .number.precision(.fractionLength(0 ... 1))).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                    HStack { Text("Empty spool weight"); Spacer(); TextField("g", value: $filament.emptySpoolWeightG, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                } header: {
                    Text("Calibration")
                } footer: {
                    Text("Flow ratio and Pressure Advance feed into your slicer profile. Transmission Distance (TD) measures translucency for lithophanes — leave 0 if unrated.")
                }
                if filament.hasOPT {
                    Section("OpenPrintTag") {
                        HStack { Text("Vendor"); Spacer(); Text(filament.optVendorId.isEmpty ? "—" : filament.optVendorId).foregroundStyle(.secondary) }
                        HStack { Text("Batch"); Spacer(); Text(filament.optBatchId.isEmpty ? "—" : filament.optBatchId).foregroundStyle(.secondary) }
                        HStack { Text("UUID"); Spacer(); Text(String(filament.optUuid.prefix(8))).foregroundStyle(.secondary) }
                        HStack { Text("Consumed"); Spacer(); Text("\(Int(filament.optConsumedWeightG))g").foregroundStyle(.secondary) }
                        HStack { Text("Container"); Spacer(); Text("\(Int(filament.optContainerWeightG))g").foregroundStyle(.secondary) }
                    }
                }
                Section("Notes") {
                    TextEditor(text: $filament.notes).frame(minHeight: 60)
                }
            }
            .navigationTitle(filament.name.isEmpty ? "New Spool" : "Edit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) { Button("Save") { onSave(); dismiss() }.bold() }
            }
        }
    }
}

struct ImportQRSheet: View {
    let onImport: ([String: String]) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var url: String = ""
    @State private var parsed: [String: String]?
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("QR URL") {
                    TextField("https://prusament.com/spool?t=PLA&c=...", text: $url, axis: .vertical)
                        .lineLimit(2 ... 5)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onChange(of: url) { _, new in tryParse(new) }
                }
                if let error {
                    Section { Text(error).foregroundStyle(.red).font(Mono.regular(11)) }
                }
                if let p = parsed {
                    Section("Detected") {
                        row("Name", p["n"] ?? "—")
                        row("Brand", p["brand"] ?? "Prusament")
                        row("Type", p["t"]?.uppercased() ?? "—")
                        row("Color", "#" + (p["c"] ?? ""))
                        row("Weight", "\(p["w"] ?? "—")g")
                        row("Length", "\(p["l"] ?? "—")m")
                        row("Batch", p["b"] ?? "—")
                        row("UUID", String((p["u"] ?? "—").prefix(8)))
                    }
                }
                Section {
                    Text("Scan a Prusament QR code with your phone Camera, copy the URL it opens to, and paste it here.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Import QR")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Import") {
                        if let p = parsed { onImport(p); dismiss() }
                    }.bold().disabled(parsed == nil)
                }
            }
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack { Text(label); Spacer(); Text(value).foregroundStyle(.secondary).font(Mono.regular(11)) }
    }

    private func tryParse(_ s: String) {
        if s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { parsed = nil; error = nil; return }
        if let p = OpenPrintTag.parsePrusamentQR(s), p["t"] != nil || p["c"] != nil {
            parsed = p; error = nil
        } else {
            parsed = nil; error = "URL doesn't look like a Prusament QR. Expected params t, c, w, l, b, u."
        }
    }
}

/// Confirmation shown when a scanned `pq://spool/<id>` QR points at a spool not in this device's
/// inventory (e.g. a card printed on another device, before iCloud has synced it). Offers a
/// one-tap import seeded from the identity baked into the QR.
struct ImportScannedSheet: View {
    let scanned: ScannedSpool
    let onImport: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("This spool isn't in your inventory yet. Import it from the scanned card?")
                        .font(Mono.regular(12))
                        .foregroundStyle(.secondary)
                }
                Section("Scanned Card") {
                    row("Name", scanned.name ?? "—")
                    row("Brand", scanned.brand ?? "—")
                    row("Type", scanned.type?.uppercased() ?? "—")
                    if let c = scanned.colorHex { row("Color", "#" + c.replacingOccurrences(of: "#", with: "")) }
                    if let n = scanned.nozzle { row("Nozzle", "\(n)°") }
                    if let b = scanned.bed { row("Bed", "\(b)°") }
                    if let f = scanned.fan { row("Fan", "\(f)%") }
                    if let fl = scanned.flow { row("Flow", fl) }
                    row("ID", String(scanned.id.prefix(8)))
                }
                Section {
                    Text("Remaining weight and price aren't on the card. You'll set those after import.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Import Spool")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Import") { onImport(); dismiss() }.bold()
                }
            }
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack { Text(label); Spacer(); Text(value).foregroundStyle(.secondary).font(Mono.regular(11)) }
    }
}

struct ImportBinSheet: View {
    let onImport: (OpenPrintTagData) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var parsed: OpenPrintTagData?
    @State private var error: String?
    @State private var showPicker = false

    var body: some View {
        NavigationStack {
            Form {
                Section("OpenPrintTag .bin") {
                    Button { showPicker = true } label: {
                        Label("Choose .bin file", systemImage: "doc.badge.arrow.up")
                    }
                }
                if let error {
                    Section { Text(error).foregroundStyle(.red).font(Mono.regular(11)) }
                }
                if let p = parsed {
                    Section("Decoded CBOR") {
                        row("Class", p.materialClass)
                        row("Vendor", p.vendorId.isEmpty ? "—" : p.vendorId)
                        row("Nominal", "\(Int(p.nominalWeightG))g")
                        row("Container", "\(Int(p.containerWeightG))g")
                        row("Consumed", "\(Int(p.consumedWeightG))g")
                        row("Length", "\(Int(p.lengthM))m")
                        row("Nozzle", "\(p.nozzleTempMin)–\(p.nozzleTempMax)°")
                        row("Bed", "\(p.bedTempMin)–\(p.bedTempMax)°")
                        row("Batch", p.batchId.isEmpty ? "—" : p.batchId)
                    }
                }
                Section {
                    Text("Generate at openprinttag.org/generator, or export from the Prusa App.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Import OPT")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Import") {
                        if let p = parsed { onImport(p); dismiss() }
                    }.bold().disabled(parsed == nil)
                }
            }
            .fileImporter(isPresented: $showPicker, allowedContentTypes: [.data], allowsMultipleSelection: false) { result in
                switch result {
                case .success(let urls):
                    guard let url = urls.first else { return }
                    let needsScopedAccess = url.startAccessingSecurityScopedResource()
                    defer { if needsScopedAccess { url.stopAccessingSecurityScopedResource() } }
                    do {
                        let data = try Data(contentsOf: url)
                        parsed = try OpenPrintTag.decode(data)
                        error = nil
                    } catch {
                        self.error = error.localizedDescription
                        parsed = nil
                    }
                case .failure(let err):
                    self.error = err.localizedDescription
                }
            }
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack { Text(label); Spacer(); Text(value).foregroundStyle(.secondary).font(Mono.regular(11)) }
    }
}

struct WeighSheet: View {
    let filament: FilamentModel
    let onSave: (Double) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var reading: Double = 0

    private var container: Double {
        if filament.hasOPT { return filament.optContainerWeightG }
        return filament.emptySpoolWeightG > 0 ? filament.emptySpoolWeightG : 218
    }
    private var remaining: Double { max(0, reading - container) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Place the spool on a scale, enter the total reading. App subtracts container weight to compute filament remaining.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("Scale Reading") {
                    HStack { Text("Total"); Spacer(); TextField("g", value: $reading, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                    HStack { Text("Container (from OPT)"); Spacer(); Text("\(Int(container))g").foregroundStyle(.secondary) }
                }
                Section {
                    HStack {
                        Text("REMAINING").font(Mono.bold(11)).tracking(2).foregroundStyle(Theme.textDim)
                        Spacer()
                        Text("\(Int(remaining))g")
                            .font(Mono.semibold(20))
                            .foregroundStyle(Theme.green)
                    }
                }
            }
            .navigationTitle("Weigh: \(filament.name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { onSave(remaining); dismiss() }.bold().disabled(reading <= container)
                }
            }
        }
    }
}
