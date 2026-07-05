import Charts
import SwiftData
import SwiftUI

struct AnalyticsView: View {
    let settings: AppSettings
    @Environment(\.modelContext) private var ctx
    @Query private var projects: [ProjectModel]
    @Query private var filaments: [FilamentModel]
    @Query private var sales: [SaleRecord]
    @State private var importingSales = false

    private var done: [ProjectModel] { projects.filter { $0.status == .done } }
    private var all: [ProjectModel] { projects.filter { $0.status != .failed } }

    /// Sales attributed to a given project.
    private func sales(for p: ProjectModel) -> [SaleRecord] {
        sales.filter { $0.projectId == p.id }
    }

    private struct Totals {
        var totalCost: Double = 0
        var totalRevenue: Double = 0
        var totalProfit: Double = 0
        var totalMinutes: Double = 0
        var totalGrams: Double = 0
        var avgCost: Double = 0
        var avgMargin: Double = 0
    }

    private func filament(for p: ProjectModel) -> FilamentModel? {
        guard let id = p.filamentId else { return nil }
        return filaments.first { $0.id == id }
    }

    private var totals: Totals {
        var t = Totals()
        var marginSum: Double = 0
        var marginCount = 0
        for p in all {
            let s = sales(for: p)
            let c = CostCalc.calc(project: p, filament: filament(for: p), settings: settings, sales: s)
            t.totalCost += c.totalCost
            t.totalMinutes += c.minutes
            t.totalGrams += c.grams
            // Revenue counts whenever there's a real sale, or a done project with a manual price.
            let hasRevenue = !s.isEmpty || (p.status == .done && p.salePrice > 0)
            if hasRevenue {
                t.totalRevenue += c.revenue
                t.totalProfit += c.profit
                if c.revenue > 0 { marginSum += c.margin; marginCount += 1 }
            }
        }
        t.avgCost = all.isEmpty ? 0 : t.totalCost / Double(all.count)
        t.avgMargin = marginCount == 0 ? 0 : marginSum / Double(marginCount)
        return t
    }

    private struct CostByProject: Identifiable {
        let id = UUID()
        let name: String
        let filament: Double
        let electric: Double
        let labor: Double
        let other: Double
        let total: Double
    }

    private var costByProject: [CostByProject] {
        all.map { p in
            let c = CostCalc.calc(project: p, filament: filament(for: p), settings: settings)
            return CostByProject(
                name: p.name.count > 18 ? String(p.name.prefix(16)) + "…" : p.name,
                filament: c.filament, electric: c.electricity, labor: c.labor,
                other: c.depreciation + c.failureMarkup,
                total: c.totalCost
            )
        }
        .sorted { $0.total > $1.total }
        .prefix(10)
        .map { $0 }
    }

    private struct FilamentByType: Identifiable {
        let id: String
        let type: String
        let grams: Double
    }

    private var filamentByType: [FilamentByType] {
        var map: [String: Double] = [:]
        for p in all {
            let c = CostCalc.calc(project: p, filament: filament(for: p), settings: settings)
            map[p.filamentType, default: 0] += c.grams
        }
        return map.map { FilamentByType(id: $0.key, type: $0.key, grams: $0.value) }
            .sorted { $0.grams > $1.grams }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                summarySection
                ratesBanner
                costSection
                filamentSection
                profitabilityTable
            }
            .padding()
            .readableWidth()
        }
        .background(Theme.bg)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { importingSales = true } label: {
                    Label("Import Sales", systemImage: "square.and.arrow.down")
                }
            }
        }
        .sheet(isPresented: $importingSales) {
            ImportSalesSheet(projects: projects) { records in
                for r in records { ctx.insert(r) }
                try? ctx.save()
            }
        }
    }

    private var ratesBanner: some View {
        let kwhPerHour = settings.printerWattage / 1000.0
        let costPerHour = kwhPerHour * settings.electricityRate
        return HStack(alignment: .center, spacing: 14) {
            Image(systemName: "bolt.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.amber)
                .frame(width: 32, height: 32)
                .background(Theme.amber.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 4))
            VStack(alignment: .leading, spacing: 2) {
                Text("\(Fmt.symbol(for: settings.currency))\(String(format: "%.3f", settings.electricityRate))/kWh")
                    .font(Mono.semibold(12))
                    .foregroundStyle(Theme.text)
                Text("Printer draws \(Int(settings.printerWattage))W · \(Fmt.symbol(for: settings.currency))\(String(format: "%.3f", costPerHour))/h electricity")
                    .font(Mono.regular(10))
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
        }
        .padding(12)
        .background(Theme.surface)
        .overlay(alignment: .leading) { Rectangle().fill(Theme.amber).frame(width: 3) }
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }

    private var summarySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            PQLabel(text: "Operations · all-time")
            let t = totals
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 1)], spacing: 1) {
                stat(label: "Production", value: Fmt.currency(t.totalCost, settings.currency), accent: Theme.purple)
                stat(label: "Revenue", value: Fmt.currency(t.totalRevenue, settings.currency), accent: Theme.blue)
                stat(label: "Net Profit", value: Fmt.currency(t.totalProfit, settings.currency), accent: t.totalProfit >= 0 ? Theme.green : Theme.red, valueColor: t.totalProfit >= 0 ? Theme.green : Theme.red)
                stat(label: "Print Hours", value: String(format: "%.1fh", t.totalMinutes / 60), accent: Theme.amber)
                stat(label: "Filament", value: String(format: "%.2fkg", t.totalGrams / 1000), accent: Theme.teal)
                stat(label: "Avg Cost", value: Fmt.currency(t.avgCost, settings.currency), accent: Theme.textMuted)
                stat(label: "Avg Margin", value: String(format: "%.1f%%", t.avgMargin), accent: t.avgMargin >= 0 ? Theme.green : Theme.red, valueColor: t.avgMargin >= 0 ? Theme.green : Theme.red)
            }
            .background(Theme.border)
            .clipShape(RoundedRectangle(cornerRadius: 2))
        }
    }

    private var costSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            PQLabel(text: "Cost by project")
            Chart {
                ForEach(costByProject) { row in
                    BarMark(x: .value("Cost", row.filament), y: .value("Project", row.name))
                        .foregroundStyle(Theme.purple)
                    BarMark(x: .value("Cost", row.electric), y: .value("Project", row.name))
                        .foregroundStyle(Theme.amber)
                    BarMark(x: .value("Cost", row.labor), y: .value("Project", row.name))
                        .foregroundStyle(Theme.blue)
                    BarMark(x: .value("Cost", row.other), y: .value("Project", row.name))
                        .foregroundStyle(Theme.pink)
                }
            }
            .chartXAxis { AxisMarks(values: .automatic) { _ in AxisGridLine().foregroundStyle(Theme.border); AxisValueLabel().font(Mono.regular(9)) } }
            .chartYAxis { AxisMarks { _ in AxisValueLabel().font(Mono.regular(9)) } }
            .frame(height: max(180, CGFloat(costByProject.count) * 28))
            .padding(12)
            .background(Theme.surface)
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 4))
        }
    }

    private var filamentSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            PQLabel(text: "Filament by type")
            Chart(filamentByType) { row in
                SectorMark(
                    angle: .value("Grams", row.grams),
                    innerRadius: .ratio(0.5),
                    angularInset: 1.5
                )
                .foregroundStyle(by: .value("Type", row.type))
                .cornerRadius(2)
            }
            .frame(height: 220)
            .padding(12)
            .background(Theme.surface)
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 4))
        }
    }

    private var profitabilityTable: some View {
        VStack(alignment: .leading, spacing: 8) {
            PQLabel(text: "Profitability ledger")
            VStack(spacing: 1) {
                ForEach(all) { p in
                    let s = sales(for: p)
                    let c = CostCalc.calc(project: p, filament: filament(for: p), settings: settings, sales: s)
                    let hasRevenue = !s.isEmpty || p.salePrice > 0
                    HStack {
                        HStack(spacing: 8) {
                            Rectangle().fill(Color(hex: p.filamentColorHex)).frame(width: 8, height: 8)
                            Text(p.name).font(Mono.medium(11)).foregroundStyle(Theme.text)
                            if !s.isEmpty {
                                Text("\(s.reduce(0) { $0 + max(1, $1.units) })×")
                                    .font(Mono.bold(8)).foregroundStyle(Theme.textDim)
                            }
                        }
                        Spacer()
                        Text(Fmt.currency(c.totalCost, settings.currency)).font(Mono.medium(11)).foregroundStyle(Theme.text)
                        if hasRevenue {
                            Text(Fmt.currency(c.profit, settings.currency))
                                .font(Mono.semibold(11))
                                .foregroundStyle(c.profit >= 0 ? Theme.green : Theme.red)
                                .frame(width: 70, alignment: .trailing)
                        } else {
                            Text("—").font(Mono.regular(11)).foregroundStyle(Theme.textDim).frame(width: 70, alignment: .trailing)
                        }
                    }
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .background(Theme.bgRaised)
                }
            }
            .background(Theme.border)
            .clipShape(RoundedRectangle(cornerRadius: 2))
        }
    }

    private func stat(label: String, value: String, accent: Color, valueColor: Color = Theme.text) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            PQLabel(text: label)
            Text(value)
                .font(Mono.semibold(18))
                .foregroundStyle(valueColor)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14).padding(.vertical, 14)
        .background(Theme.bgRaised)
        .overlay(alignment: .top) { Rectangle().fill(accent).frame(height: 2) }
    }
}
