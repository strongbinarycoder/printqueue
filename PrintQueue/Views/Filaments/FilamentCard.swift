import SwiftUI

struct FilamentCard: View {
    let filament: FilamentModel
    let allocated: Double
    let settings: AppSettings
    let onEdit: () -> Void
    let onWeigh: () -> Void
    let onDelete: () -> Void

    @State private var showDeleteConfirm = false
    @State private var showLabel = false

    private var color: Color { Color(hex: filament.colorHex) }
    private var pct: Double { filament.remainingPct }
    private var remColor: Color { pct > 50 ? Theme.green : pct > 20 ? Theme.amber : Theme.red }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    Circle().fill(color)
                        .frame(width: 56, height: 56)
                        .overlay(Circle().stroke(Theme.borderStrong, lineWidth: 2))
                        .shadow(color: color.opacity(0.4), radius: 8, x: 0, y: 3)
                    Text(filament.type)
                        .font(Mono.bold(9)).tracking(0.6)
                        .foregroundStyle(color.contrasting())
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(filament.brand.uppercased())
                            .font(Mono.bold(9)).tracking(2)
                            .foregroundStyle(Theme.textDim)
                        if filament.hasOPT { optBadge }
                    }
                    Text(filament.name)
                        .font(Mono.semibold(14))
                        .foregroundStyle(Theme.text)
                        .lineLimit(2)
                    Text("\(Fmt.currency(filament.pricePerKg, settings.currency))/kg")
                        .font(Mono.regular(10))
                        .foregroundStyle(Theme.textMuted)
                }
                Spacer()
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("REMAINING").font(Mono.bold(9)).tracking(2).foregroundStyle(Theme.textDim)
                    Spacer()
                    Text("\(Int(filament.remainingG))g · \(Int(pct))%")
                        .font(Mono.semibold(11))
                        .foregroundStyle(remColor)
                }
                ProgressBarView(value: filament.remainingG, max: filament.weightG, color: remColor)
                if allocated > 0 {
                    Text("\(Int(allocated))g allocated to queue")
                        .font(Mono.regular(9))
                        .foregroundStyle(Theme.amber.opacity(0.85))
                }
            }

            HStack(spacing: 6) {
                tempBlock(label: "NOZZLE", lo: nozzleLow, hi: nozzleHigh, tint: Theme.red)
                tempBlock(label: "BED", lo: bedLow, hi: bedHigh, tint: Theme.amber)
            }

            if hasCalibration {
                HStack(spacing: 6) {
                    if filament.flowRatio != 1.0 && filament.flowRatio > 0 {
                        PQChip(text: String(format: "flow %.2f", filament.flowRatio), color: Theme.teal, icon: "drop.fill")
                    }
                    if filament.transmissionDistance > 0 {
                        PQChip(text: String(format: "TD %.1f", filament.transmissionDistance), color: Theme.purple, icon: "sun.max.fill")
                    }
                    if filament.maxVolumetricSpeed > 0 {
                        PQChip(text: String(format: "%.0f mm³/s", filament.maxVolumetricSpeed), color: Theme.blue, icon: "gauge.medium")
                    }
                    Spacer(minLength: 0)
                }
            }

            if filament.dryingRequired {
                HStack(spacing: 6) {
                    Image(systemName: "wind").font(.system(size: 10)).foregroundStyle(Theme.amber)
                    Text("Dry at \(filament.dryTemp)° for \(filament.dryHours)h")
                        .font(Mono.medium(10))
                        .foregroundStyle(Theme.amber)
                }
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(Color.orange.opacity(0.08))
                .overlay(RoundedRectangle(cornerRadius: 2).stroke(Theme.amber.opacity(0.2), lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 2))
            }

            HStack(spacing: 6) {
                Button(action: onWeigh) {
                    Label("Weigh", systemImage: "scalemass")
                        .font(Mono.medium(10))
                        .lineLimit(1)
                        .fixedSize()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                Button(action: onEdit) {
                    Label("Edit", systemImage: "pencil")
                        .font(Mono.medium(10))
                        .lineLimit(1)
                        .fixedSize()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                Button { showLabel = true } label: {
                    Label("Label", systemImage: "barcode.viewfinder")
                        .font(Mono.medium(10))
                        .lineLimit(1)
                        .fixedSize()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                Spacer(minLength: 0)
                Button(role: .destructive) { showDeleteConfirm = true } label: {
                    Image(systemName: "trash").font(.system(size: 11))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(14)
        .background(Theme.surface)
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .confirmationDialog("Delete \(filament.name)?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete", role: .destructive, action: onDelete)
            Button("Cancel", role: .cancel) { }
        }
        .sheet(isPresented: $showLabel) {
            SwatchCardPreviewSheet(filament: filament)
        }
    }

    private var hasCalibration: Bool {
        (filament.flowRatio != 1.0 && filament.flowRatio > 0)
            || filament.transmissionDistance > 0
            || filament.maxVolumetricSpeed > 0
    }

    private var nozzleLow: Int { filament.hasOPT ? filament.optNozzleTempMin : filament.nozzleTempMin }
    private var nozzleHigh: Int { filament.hasOPT ? filament.optNozzleTempMax : filament.nozzleTempMax }
    private var bedLow: Int { filament.hasOPT ? filament.optBedTempMin : filament.bedTempMin }
    private var bedHigh: Int { filament.hasOPT ? filament.optBedTempMax : filament.bedTempMax }

    private var optBadge: some View {
        HStack(spacing: 3) {
            Image(systemName: "wave.3.right").font(.system(size: 8, weight: .bold))
            Text("NFC").font(Mono.bold(8)).tracking(1.5)
        }
        .foregroundStyle(Theme.teal)
        .padding(.horizontal, 5).padding(.vertical, 2)
        .background(Theme.teal.opacity(0.08))
        .overlay(RoundedRectangle(cornerRadius: 2).stroke(Theme.teal.opacity(0.3), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 2))
    }

    private func tempBlock(label: String, lo: Int, hi: Int, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(Mono.bold(8)).tracking(2).foregroundStyle(tint)
            Text("\(lo)–\(hi)°").font(Mono.medium(11)).foregroundStyle(Theme.text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8).padding(.vertical, 6)
        .background(tint.opacity(0.06))
        .overlay(RoundedRectangle(cornerRadius: 2).stroke(tint.opacity(0.15), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 2))
    }
}
