import SwiftData
import SwiftUI

enum FilamentTab: String, CaseIterable, Identifiable {
    case mine, defaults
    var id: String { rawValue }
    var label: String { self == .mine ? "My Spools" : "Defaults" }
}

struct FilamentsView: View {
    let settings: AppSettings
    /// A spool decoded from a scanned `pq://spool/<id>` QR, routed here from RootView.
    var scannedSpool: Binding<ScannedSpool?> = .constant(nil)
    @Environment(\.modelContext) private var ctx
    @Query private var filaments: [FilamentModel]
    @Query private var projects: [ProjectModel]
    @State private var editing: FilamentModel?
    @State private var importQR = false
    @State private var importBin = false
    @State private var weighing: FilamentModel?
    @State private var filter = ""
    @State private var tab: FilamentTab = .mine
    @State private var importCandidate: ScannedSpool?

    private var filtered: [FilamentModel] {
        if filter.isEmpty { return filaments }
        let q = filter.lowercased()
        return filaments.filter { $0.name.lowercased().contains(q) || $0.brand.lowercased().contains(q) || $0.type.lowercased().contains(q) }
    }

    private var lowStock: [FilamentModel] {
        filaments.filter { $0.remainingPct < 25 }
    }

    private func allocated(for filament: FilamentModel) -> Double {
        projects.filter { $0.filamentId == filament.id && ($0.status == .queued || $0.status == .printing) }
            .reduce(0) { $0 + $1.gramsEstimate }
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("View", selection: $tab) {
                ForEach(FilamentTab.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.top, 8)
            .padding(.bottom, 4)

            ScrollView {
                VStack(spacing: 14) {
                    if tab == .mine {
                        if !lowStock.isEmpty { lowStockBanner }
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 12)], spacing: 12) {
                            ForEach(filtered) { f in
                                FilamentCard(
                                    filament: f,
                                    allocated: allocated(for: f),
                                    settings: settings,
                                    onEdit: { editing = f },
                                    onWeigh: { weighing = f },
                                    onDelete: { ctx.delete(f); try? ctx.save() }
                                )
                            }
                        }
                    } else {
                        defaultsList
                    }
                }
                .padding()
            }
        }
        .background(Theme.bg)
        .searchable(text: $filter, prompt: tab == .mine ? "Filter spools" : "Filter profiles")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { addManual() } label: { Label("Add manually", systemImage: "plus") }
                    Button { importQR = true } label: { Label("Import Prusament QR", systemImage: "qrcode.viewfinder") }
                    Button { importBin = true } label: { Label("Import .bin (OPT)", systemImage: "doc.badge.arrow.up") }
                } label: {
                    Label("Add", systemImage: "plus")
                }
            }
        }
        .sheet(item: $editing) { f in
            FilamentEditSheet(filament: f) { try? ctx.save() }
        }
        .sheet(isPresented: $importQR) {
            ImportQRSheet { dict in
                let f = filamentFromQR(dict)
                ctx.insert(f); try? ctx.save()
            }
        }
        .sheet(isPresented: $importBin) {
            ImportBinSheet { opt in
                let f = filamentFromOPT(opt)
                ctx.insert(f); try? ctx.save()
            }
        }
        .sheet(item: $weighing) { f in
            WeighSheet(filament: f) { newRemaining in
                f.remainingG = newRemaining; try? ctx.save()
            }
        }
        .sheet(item: $importCandidate) { scanned in
            ImportScannedSheet(scanned: scanned) {
                let f = filamentFromScanned(scanned)
                ctx.insert(f); try? ctx.save()
                tab = .mine
                editing = f
            }
        }
        .onChange(of: scannedSpool.wrappedValue) { _, new in
            if let new { resolveScanned(new) }
        }
        .onAppear {
            // Catch a link that arrived before this view was on screen.
            if let pending = scannedSpool.wrappedValue { resolveScanned(pending) }
        }
    }

    /// Routes a scanned spool: open it if it already exists locally, otherwise offer to import.
    private func resolveScanned(_ scanned: ScannedSpool) {
        scannedSpool.wrappedValue = nil
        tab = .mine
        filter = ""
        if let existing = filaments.first(where: { $0.id == scanned.id }) {
            editing = existing
        } else {
            importCandidate = scanned
        }
    }

    /// Builds a new spool from the identity carried in a scanned QR. Temp ranges fall back to
    /// PLA-ish defaults when a field is absent. The original `id` is preserved so the card and the
    /// spool stay linked across devices.
    private func filamentFromScanned(_ s: ScannedSpool) -> FilamentModel {
        let type = s.type?.uppercased() ?? "PLA"
        let color = "#" + (s.colorHex?.replacingOccurrences(of: "#", with: "") ?? "888888")
        let name = s.name ?? "\(type) Spool"
        let brand = s.brand ?? "Generic"
        let f = FilamentModel(id: s.id, name: name, brand: brand, type: type, colorHex: color)
        if let (lo, hi) = s.nozzleRange { f.nozzleTempMin = lo; f.nozzleTempMax = hi }
        if let (lo, hi) = s.bedRange { f.bedTempMin = lo; f.bedTempMax = hi }
        if let (lo, hi) = s.fanRange { f.fanMinPct = lo; f.fanMaxPct = hi }
        if let flow = s.flowRatio { f.flowRatio = flow }
        f.dryingRequired = ["PETG", "ABS", "PA", "TPU", "ASA", "PC"].contains { type.contains($0) }
        return f
    }

    private var defaultsProfiles: [FilamentProfile] {
        let q = filter.lowercased()
        guard !q.isEmpty else { return FilamentDefaults.all }
        return FilamentDefaults.all.filter {
            $0.brand.lowercased().contains(q) || $0.line.lowercased().contains(q) || $0.material.lowercased().contains(q)
        }
    }

    @ViewBuilder
    private var defaultsList: some View {
        let grouped = Dictionary(grouping: defaultsProfiles) { $0.brand }
        let brands = grouped.keys.sorted()
        VStack(alignment: .leading, spacing: 18) {
            Text("Brand defaults pre-fill nozzle/bed/fan temperatures, flow ratio, max volumetric speed, and drying schedule. Tap one to seed a new spool.")
                .font(Mono.regular(11))
                .foregroundStyle(Theme.textSecondary)
                .padding(.horizontal, 2)
            ForEach(brands, id: \.self) { brand in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(brand.uppercased())
                            .font(Mono.bold(10)).tracking(2)
                            .foregroundStyle(Theme.textMuted)
                        Spacer()
                        Text("\(grouped[brand]?.count ?? 0)")
                            .font(Mono.medium(10))
                            .foregroundStyle(Theme.textDim)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 10)], spacing: 10) {
                        ForEach(grouped[brand] ?? []) { profile in
                            DefaultProfileCard(profile: profile) { seedSpool(profile) }
                        }
                    }
                }
            }
        }
    }

    private func seedSpool(_ profile: FilamentProfile) {
        let f = FilamentDefaults.makeSpool(from: profile)
        ctx.insert(f)
        try? ctx.save()
        tab = .mine
        editing = f
    }

    private var lowStockBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.red)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(lowStock.count) spool\(lowStock.count == 1 ? "" : "s") low")
                    .font(Mono.semibold(11))
                    .foregroundStyle(Theme.text)
                Text(lowStock.prefix(2).map { "\($0.name) (\(Int($0.remainingG))g)" }.joined(separator: " · "))
                    .font(Mono.regular(10))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }
            Spacer()
        }
        .padding(12)
        .background(Color.red.opacity(0.06))
        .overlay(alignment: .leading) { Rectangle().fill(Theme.red).frame(width: 3) }
        .overlay(RoundedRectangle(cornerRadius: 2).stroke(Theme.red.opacity(0.2), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 2))
    }

    private func addManual() {
        let f = FilamentModel(name: "New Spool", brand: "Generic", type: "PLA", colorHex: "#888888")
        ctx.insert(f)
        editing = f
    }

    private func filamentFromQR(_ d: [String: String]) -> FilamentModel {
        let type = d["t"]?.uppercased() ?? "PLA"
        let color = "#" + (d["c"]?.replacingOccurrences(of: "#", with: "") ?? "888888")
        let name = d["n"] ?? "\(type) Spool"
        let brand = d["brand"] ?? "Prusament"
        let weight = Double(d["w"] ?? "1000") ?? 1000
        let f = FilamentModel(name: name, brand: brand, type: type, colorHex: color)
        f.weightG = weight
        f.remainingG = weight
        f.pricePerKg = 29.99
        f.lengthM = Double(d["l"] ?? "")
        if let ntmin = Int(d["ntmin"] ?? "") { f.nozzleTempMin = ntmin }
        if let ntmax = Int(d["ntmax"] ?? "") { f.nozzleTempMax = ntmax }
        if let btmin = Int(d["btmin"] ?? "") { f.bedTempMin = btmin }
        if let btmax = Int(d["btmax"] ?? "") { f.bedTempMax = btmax }
        f.dryingRequired = ["PETG", "ABS", "PA", "TPU", "ASA", "PC"].contains { type.contains($0) }
        f.hasOPT = true
        f.optColorHex = color.replacingOccurrences(of: "#", with: "")
        f.optNominalWeightG = weight
        f.optContainerWeightG = 218
        f.optDiameter = 1.75
        f.optLengthM = Double(d["l"] ?? "0") ?? 0
        f.optNozzleTempMin = f.nozzleTempMin; f.optNozzleTempMax = f.nozzleTempMax
        f.optBedTempMin = f.bedTempMin; f.optBedTempMax = f.bedTempMax
        f.optVendorId = brand
        f.optBatchId = d["b"] ?? ""
        f.optUuid = d["u"] ?? ""
        f.optLastUpdated = Date()
        return f
    }

    private func filamentFromOPT(_ opt: OpenPrintTagData) -> FilamentModel {
        let types = ["PLA", "PETG", "ABS", "TPU", "PA-CF", "ASA", "PC"]
        let type = (1 ... types.count).contains(opt.materialType) ? types[opt.materialType - 1] : "PLA"
        let color = "#" + opt.colorHex.replacingOccurrences(of: "#", with: "")
        let net = opt.nominalWeightG - opt.containerWeightG
        let f = FilamentModel(name: "\(opt.vendorId.isEmpty ? "Imported" : opt.vendorId) \(opt.batchId.prefix(6))", brand: opt.vendorId.isEmpty ? "Unknown" : opt.vendorId, type: type, colorHex: color)
        f.weightG = net
        f.remainingG = max(0, net - opt.consumedWeightG)
        f.pricePerKg = 30
        f.diameterMm = opt.diameter
        f.lengthM = opt.lengthM
        f.nozzleTempMin = opt.nozzleTempMin; f.nozzleTempMax = opt.nozzleTempMax
        f.bedTempMin = opt.bedTempMin; f.bedTempMax = opt.bedTempMax
        f.hasOPT = true
        f.optMaterialClass = opt.materialClass
        f.optMaterialType = opt.materialType
        f.optColorHex = opt.colorHex
        f.optNominalWeightG = opt.nominalWeightG
        f.optContainerWeightG = opt.containerWeightG
        f.optConsumedWeightG = opt.consumedWeightG
        f.optDiameter = opt.diameter
        f.optLengthM = opt.lengthM
        f.optNozzleTempMin = opt.nozzleTempMin; f.optNozzleTempMax = opt.nozzleTempMax
        f.optBedTempMin = opt.bedTempMin; f.optBedTempMax = opt.bedTempMax
        f.optVendorId = opt.vendorId
        f.optBatchId = opt.batchId
        f.optUuid = opt.uuid
        f.optTags = opt.tags
        f.optLastUpdated = Date()
        return f
    }
}

private struct DefaultProfileCard: View {
    let profile: FilamentProfile
    let onAdd: () -> Void
    @State private var hover = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(profile.line)
                        .font(Mono.semibold(13))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                    Text(profile.brand.uppercased())
                        .font(Mono.bold(9)).tracking(2)
                        .foregroundStyle(Theme.textDim)
                }
                Spacer()
                Text(profile.material)
                    .font(Mono.bold(10)).tracking(1.4)
                    .foregroundStyle(materialColor)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(materialColor.opacity(0.12))
                    .overlay(RoundedRectangle(cornerRadius: 2).stroke(materialColor.opacity(0.3), lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 2))
            }

            HStack(spacing: 4) {
                miniSpec("Nozzle", "\(profile.nozzleMin)–\(profile.nozzleMax)°")
                miniSpec("Bed", "\(profile.bedMin)–\(profile.bedMax)°")
                miniSpec("Flow", String(format: "%.2f", profile.flowRatio))
                if profile.maxVolumetricSpeed > 0 {
                    miniSpec("MVS", String(format: "%.0f", profile.maxVolumetricSpeed))
                }
            }

            if !profile.notes.isEmpty {
                Text(profile.notes)
                    .font(Mono.regular(10))
                    .foregroundStyle(Theme.textMuted)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                if profile.dryingRequired {
                    HStack(spacing: 3) {
                        Image(systemName: "wind").font(.system(size: 9, weight: .semibold))
                        Text("\(profile.dryTempC)°/\(profile.dryHours)h")
                            .font(Mono.medium(10))
                    }
                    .foregroundStyle(Theme.amber)
                }
                Spacer()
                Button(action: onAdd) {
                    Label("Add Spool", systemImage: "plus.circle.fill")
                        .font(Mono.medium(11))
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.purple)
                .controlSize(.small)
            }
        }
        .padding(12)
        .background(Theme.surface)
        .overlay(RoundedRectangle(cornerRadius: 3).stroke(Theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 3))
    }

    private var materialColor: Color {
        switch profile.material {
        case "PLA": return Theme.green
        case "PETG": return Theme.amber
        case "ABS", "ASA": return Theme.red
        case "TPU": return Theme.pink
        case "PA-CF", "PA612-CF", "PCTG": return Theme.teal
        case "PC": return Theme.blue
        default: return Theme.textSecondary
        }
    }

    private func miniSpec(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label.uppercased())
                .font(Mono.bold(8)).tracking(1.4)
                .foregroundStyle(Theme.textDim)
            Text(value)
                .font(Mono.medium(10))
                .foregroundStyle(Theme.text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 6).padding(.vertical, 4)
        .background(Theme.bgRaised)
        .overlay(RoundedRectangle(cornerRadius: 2).stroke(Theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 2))
    }
}
