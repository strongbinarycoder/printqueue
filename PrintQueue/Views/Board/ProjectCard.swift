import SwiftUI

struct ProjectCard: View {
    let project: ProjectModel
    let filament: FilamentModel?
    let settings: AppSettings
    var sales: [SaleRecord] = []

    var costs: CostBreakdown { CostCalc.calc(project: project, filament: filament, settings: settings, sales: sales) }
    var accent: Color { Color(hex: project.filamentColorHex) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(project.name)
                        .font(Mono.semibold(14))
                        .foregroundStyle(Theme.text)
                        .lineLimit(2)
                    Text("#\(project.id.suffix(6)) · P\(project.priority)")
                        .font(Mono.regular(9))
                        .tracking(1.5)
                        .foregroundStyle(Theme.textDim)
                }
                Spacer()
            }

            FlowLayout(spacing: 4) {
                PQChip(text: project.filamentType, color: accent)
                PQChip(text: String(format: "%.2fmm", project.layerHeight))
                PQChip(text: "\(project.infill)% \(project.infillPattern)")
                if project.ironing { PQChip(text: "iron", color: Theme.teal) }
                if project.supports { PQChip(text: "supp", color: Theme.amber) }
                if project.brim { PQChip(text: "brim") }
            }

            HStack(spacing: 12) {
                statBlock(label: "MASS", value: "\(Int(costs.grams))g")
                statBlock(label: "TIME", value: Fmt.minutes(costs.minutes))
                statBlock(label: "COST", value: Fmt.currency(costs.totalCost, settings.currency))
            }

            if project.salePrice > 0 || !sales.isEmpty {
                Divider().overlay(Theme.border)
                HStack {
                    Text(sales.isEmpty ? "PROFIT" : "PROFIT · \(sales.reduce(0) { $0 + max(1, $1.units) }) SOLD")
                        .font(Mono.bold(9)).tracking(2)
                        .foregroundStyle(Theme.textDim)
                    Spacer()
                    Text("\(costs.profit >= 0 ? "+" : "")\(Fmt.currency(costs.profit, settings.currency)) · \(Int(costs.margin))%")
                        .font(Mono.semibold(11))
                        .foregroundStyle(costs.profit >= 0 ? Theme.green : Theme.red)
                }
            }
        }
        .padding(12)
        .background(Theme.surface)
        .overlay(alignment: .leading) {
            Rectangle().fill(accent).frame(width: 3)
        }
        .overlay(RoundedRectangle(cornerRadius: 2).stroke(Theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 2))
    }

    private func statBlock(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(Mono.bold(8)).tracking(1.8)
                .foregroundStyle(Theme.textDim)
            Text(value)
                .font(Mono.medium(11))
                .foregroundStyle(Theme.text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Tiny flow/wrap layout for chips. SwiftUI's HStack overflows.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        for v in subviews {
            let size = v.sizeThatFits(.unspecified)
            if x + size.width > width {
                x = 0; y += rowHeight + spacing; rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x: CGFloat = bounds.minX, y: CGFloat = bounds.minY, rowHeight: CGFloat = 0
        for v in subviews {
            let size = v.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX {
                x = bounds.minX; y += rowHeight + spacing; rowHeight = 0
            }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
