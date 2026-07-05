import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI
import UniformTypeIdentifiers

/// 40×30 mm spool label, rendered at print scale.
/// Designed for the Filament Swatch System physical label book.
struct SwatchCardView: View {
    let filament: FilamentModel

    // 40mm × 30mm → at 12 pts/mm → 480 × 360 pts. This stays crisp when
    // exported via ImageRenderer at scale=3 (Retina 300 dpi).
    static let widthPts: CGFloat = 480
    static let heightPts: CGFloat = 360

    var body: some View {
        let swatch = Color(hex: filament.colorHex)
        let textColor = swatch.contrasting()
        let isLight = textColor == Theme.bg

        ZStack(alignment: .topLeading) {
            swatch
            VStack(alignment: .leading, spacing: 0) {
                // Header band
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(filament.brand.uppercased())
                            .font(.system(size: 16, weight: .bold, design: .monospaced))
                            .tracking(2)
                            .foregroundStyle(textColor.opacity(0.7))
                        Text(filament.name)
                            .font(.system(size: 26, weight: .bold, design: .monospaced))
                            .foregroundStyle(textColor)
                            .lineLimit(2)
                            .minimumScaleFactor(0.55)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Text(filament.type)
                        .font(.system(size: 22, weight: .heavy, design: .monospaced))
                        .tracking(1)
                        .foregroundStyle(textColor)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(textColor.opacity(0.15))
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(textColor.opacity(0.4), lineWidth: 1.5))
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)

                Rectangle().fill(textColor.opacity(0.25)).frame(height: 1).padding(.top, 10)

                // Spec grid — 2 columns, 3 rows
                HStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 6) {
                        spec(label: "NOZZLE", value: "\(nozzleLow)–\(nozzleHigh)°C", color: textColor, isLight: isLight)
                        spec(label: "BED", value: "\(bedLow)–\(bedHigh)°C", color: textColor, isLight: isLight)
                        spec(label: "FAN", value: "\(filament.fanMinPct)–\(filament.fanMaxPct)%", color: textColor, isLight: isLight)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .leading, spacing: 6) {
                        spec(label: "FLOW", value: String(format: "%.2f", filament.flowRatio), color: textColor, isLight: isLight)
                        if filament.maxVolumetricSpeed > 0 {
                            spec(label: "MAX VOL.", value: String(format: "%.0f mm³/s", filament.maxVolumetricSpeed), color: textColor, isLight: isLight)
                        } else if filament.pressureAdvance > 0 {
                            spec(label: "PA / K", value: String(format: "%.3f", filament.pressureAdvance), color: textColor, isLight: isLight)
                        } else {
                            spec(label: "Ø", value: String(format: "%.2f mm", filament.diameterMm), color: textColor, isLight: isLight)
                        }
                        if filament.transmissionDistance > 0 {
                            spec(label: "TD", value: String(format: "%.1f", filament.transmissionDistance), color: textColor, isLight: isLight, icon: "sun.max.fill")
                        } else {
                            spec(label: "Ø", value: String(format: "%.2f mm", filament.diameterMm), color: textColor, isLight: isLight)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)

                Spacer()

                // Footer: hex + drying + identity marker (NFC badge if OPT, QR otherwise)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(filament.colorHex.uppercased())
                            .font(.system(size: 14, weight: .semibold, design: .monospaced))
                            .tracking(1.3)
                            .foregroundStyle(textColor.opacity(0.85))
                        if filament.dryingRequired {
                            HStack(spacing: 4) {
                                Image(systemName: "wind").font(.system(size: 11, weight: .semibold))
                                Text("DRY \(filament.dryTemp)°/\(filament.dryHours)h")
                                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                                    .tracking(1)
                            }
                            .foregroundStyle(textColor.opacity(0.85))
                        }
                        if !filament.optBatchId.isEmpty && filament.hasOPT {
                            Text("BATCH \(filament.optBatchId)")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .tracking(1)
                                .foregroundStyle(textColor.opacity(0.65))
                        }
                    }
                    Spacer()
                    if filament.hasOPT {
                        nfcBadge(textColor: textColor)
                    } else {
                        qrBlock
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 14)
            }
        }
        .frame(width: Self.widthPts, height: Self.heightPts)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(textColor.opacity(0.15), lineWidth: 1))
    }

    @ViewBuilder
    private var qrBlock: some View {
        if let cg = SwatchCardView.qrImage(content: qrPayload) {
            Image(decorative: cg, scale: 1, orientation: .up)
                .interpolation(.none)
                .resizable()
                .frame(width: 56, height: 56)
                .padding(5)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 5))
        }
    }

    @ViewBuilder
    private func nfcBadge(textColor: Color) -> some View {
        VStack(spacing: 4) {
            Image(systemName: "wave.3.right")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(textColor.opacity(0.9))
            Text("NFC")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .tracking(2)
                .foregroundStyle(textColor.opacity(0.7))
        }
        .frame(width: 56, height: 56)
        .padding(5)
        .background(textColor.opacity(0.10))
        .overlay(RoundedRectangle(cornerRadius: 5).stroke(textColor.opacity(0.3), lineWidth: 1.5))
        .clipShape(RoundedRectangle(cornerRadius: 5))
    }

    private var qrPayload: String {
        var c = URLComponents()
        c.scheme = "pq"
        c.host = "spool"
        c.path = "/" + filament.id
        c.queryItems = [
            URLQueryItem(name: "b", value: filament.brand),
            URLQueryItem(name: "n", value: filament.name),
            URLQueryItem(name: "t", value: filament.type),
            URLQueryItem(name: "c", value: filament.colorHex),
            URLQueryItem(name: "nz", value: "\(nozzleLow)-\(nozzleHigh)"),
            URLQueryItem(name: "bd", value: "\(bedLow)-\(bedHigh)"),
            URLQueryItem(name: "fn", value: "\(filament.fanMinPct)-\(filament.fanMaxPct)"),
            URLQueryItem(name: "fl", value: String(format: "%.2f", filament.flowRatio)),
        ]
        return c.url?.absoluteString ?? ""
    }

    static func qrImage(content: String) -> CGImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(content.utf8)
        filter.correctionLevel = "M"
        guard let out = filter.outputImage else { return nil }
        let scaled = out.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        return CIContext().createCGImage(scaled, from: scaled.extent)
    }

    private var nozzleLow: Int { filament.hasOPT ? filament.optNozzleTempMin : filament.nozzleTempMin }
    private var nozzleHigh: Int { filament.hasOPT ? filament.optNozzleTempMax : filament.nozzleTempMax }
    private var bedLow: Int { filament.hasOPT ? filament.optBedTempMin : filament.bedTempMin }
    private var bedHigh: Int { filament.hasOPT ? filament.optBedTempMax : filament.bedTempMax }

    private func spec(label: String, value: String, color: Color, isLight: Bool, icon: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 3) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(color.opacity(0.7))
                }
                Text(label)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.6)
                    .foregroundStyle(color.opacity(0.55))
            }
            Text(value)
                .font(.system(size: 18, weight: .semibold, design: .monospaced))
                .foregroundStyle(color)
        }
    }
}

@MainActor
enum SwatchCardExport {
    /// Render to PNG. Returns a temporary file URL ready to feed into ShareLink.
    static func png(filament: FilamentModel) -> URL? {
        let renderer = ImageRenderer(content: SwatchCardView(filament: filament))
        renderer.scale = 3.0
        guard let image = renderer.uiImage, let data = image.pngData() else { return nil }
        return write(data: data, name: filenameBase(filament), ext: "png")
    }

    /// Render to PDF at exact print size (40×30 mm). Returns a temp file URL.
    static func pdf(filament: FilamentModel) -> URL? {
        // PDF uses 72 dpi → 1 mm = 72 / 25.4 pts ≈ 2.835 pts.
        // We design at 480×360 pts (12 pt/mm); for a 40×30 mm PDF page, target
        // 40*2.835 × 30*2.835 ≈ 113.4 × 85.0 pts and let the renderer scale.
        let pageSize = CGSize(width: 40.0 * 72.0 / 25.4, height: 30.0 * 72.0 / 25.4)
        let renderer = ImageRenderer(content: SwatchCardView(filament: filament))
        renderer.proposedSize = ProposedViewSize(width: SwatchCardView.widthPts, height: SwatchCardView.heightPts)

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(filenameBase(filament)).pdf")
        var box = CGRect(origin: .zero, size: pageSize)
        guard let consumer = CGDataConsumer(url: url as CFURL), let pdfContext = CGContext(consumer: consumer, mediaBox: &box, nil) else {
            return nil
        }

        renderer.render { renderedSize, drawer in
            pdfContext.beginPDFPage(nil)
            // Scale 480×360 pts of SwiftUI canvas down into the 113.4 × 85 pt PDF page.
            let scaleX = pageSize.width / renderedSize.width
            let scaleY = pageSize.height / renderedSize.height
            pdfContext.scaleBy(x: scaleX, y: scaleY)
            drawer(pdfContext)
            pdfContext.endPDFPage()
        }
        pdfContext.closePDF()
        return url
    }

    private static func filenameBase(_ filament: FilamentModel) -> String {
        let safe = "\(filament.brand)-\(filament.name)"
            .lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "-")
        return "swatch-\(safe.isEmpty ? "label" : safe)"
    }

    private static func write(data: Data, name: String, ext: String) -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(name).\(ext)")
        do { try data.write(to: url); return url } catch { return nil }
    }
}

/// Modal preview + share controls.
struct SwatchCardPreviewSheet: View {
    let filament: FilamentModel
    @Environment(\.dismiss) private var dismiss
    @State private var pngURL: URL?
    @State private var pdfURL: URL?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    // Live preview at half scale so it fits comfortably on iPhone.
                    SwatchCardView(filament: filament)
                        .scaleEffect(0.55)
                        .frame(width: SwatchCardView.widthPts * 0.55, height: SwatchCardView.heightPts * 0.55)
                        .shadow(color: .black.opacity(0.35), radius: 18, x: 0, y: 8)
                        .padding(.top, 8)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("PRINT TARGET")
                            .font(Mono.bold(9)).tracking(2)
                            .foregroundStyle(Theme.textMuted)
                        Text("40 × 30 mm label")
                            .font(Mono.semibold(13)).foregroundStyle(Theme.text)
                        Text("Designed for the Filament Swatch System label book. PDF prints at exact physical size; PNG renders at 1440 × 1080 px for label-printer apps.")
                            .font(Mono.regular(11))
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(Theme.surface)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.border, lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 4))

                    VStack(spacing: 10) {
                        if let pdfURL {
                            ShareLink(item: pdfURL) {
                                Label("Share PDF (true 40 × 30 mm)", systemImage: "square.and.arrow.up")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Theme.purple)
                        }
                        if let pngURL {
                            ShareLink(item: pngURL) {
                                Label("Share PNG", systemImage: "photo")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
                .padding()
            }
            .background(Theme.bg)
            .navigationTitle("Swatch Card")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } }
            }
            .task {
                pngURL = SwatchCardExport.png(filament: filament)
                pdfURL = SwatchCardExport.pdf(filament: filament)
            }
        }
    }
}
