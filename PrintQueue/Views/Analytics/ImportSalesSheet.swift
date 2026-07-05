import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Imports a marketplace order CSV (Etsy/Shopify/Amazon export), matches each row to a project,
/// lets the user review/assign, then saves SaleRecords. No backend - the user exports the CSV from
/// their seller dashboard.
struct ImportSalesSheet: View {
    let projects: [ProjectModel]
    let onImport: ([SaleRecord]) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var picking = false
    @State private var channel = ""
    @State private var staged: [StagedSale] = []
    @State private var error: String?

    /// A parsed row plus its (editable) chosen project.
    private struct StagedSale: Identifiable {
        let id = UUID()
        var row: SalesCSV.Row
        var projectId: String?
    }

    private var matchedCount: Int { staged.filter { $0.projectId != nil }.count }

    var body: some View {
        NavigationStack {
            Group {
                if let error {
                    ContentUnavailableView {
                        Label("Couldn't read CSV", systemImage: "doc.questionmark")
                    } description: { Text(error) } actions: {
                        Button("Choose another file") { picking = true }
                    }
                } else if staged.isEmpty {
                    emptyState
                } else {
                    reviewList
                }
            }
            .background(Theme.bg)
            .navigationTitle(staged.isEmpty ? "Import Sales" : "\(channel) · \(staged.count) sales")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                if !staged.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Import \(staged.count)") { commit() }.bold()
                    }
                }
            }
            .fileImporter(isPresented: $picking, allowedContentTypes: [.commaSeparatedText, .text, .plainText]) { result in
                handlePick(result)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "tray.and.arrow.down")
                .font(.system(size: 40)).foregroundStyle(Theme.purple)
            Text("Import a sales CSV")
                .font(Mono.semibold(15)).foregroundStyle(Theme.text)
            Text("Export your orders from Etsy (Shop Manager → Settings → Download Data → Order Items), Shopify, or Amazon, then choose the CSV file. Sales are matched to projects by SKU or name.")
                .font(Mono.regular(11))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            Button { picking = true } label: {
                Label("Choose CSV file", systemImage: "doc.badge.plus")
            }
            .buttonStyle(.borderedProminent).tint(Theme.purple)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var reviewList: some View {
        List {
            Section {
                HStack {
                    Text("\(matchedCount) of \(staged.count) matched")
                        .font(Mono.medium(11)).foregroundStyle(Theme.textSecondary)
                    Spacer()
                }
            }
            Section {
                ForEach($staged) { $item in
                    row($item)
                }
            } footer: {
                Text("Unmatched sales still import (you can assign them later). Net = gross + shipping − fees; tax is stored but excluded from profit.")
            }
        }
        .listStyle(.insetGrouped)
    }

    private func row(_ item: Binding<StagedSale>) -> some View {
        let r = item.wrappedValue.row
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(r.itemName.isEmpty ? (r.sku.isEmpty ? "Sale" : r.sku) : r.itemName)
                    .font(Mono.semibold(12)).foregroundStyle(Theme.text).lineLimit(1)
                Spacer()
                Text("\(r.units)× · net \(Fmt.currency(r.gross + r.shipping - r.platformFee, r.currency))")
                    .font(Mono.medium(10)).foregroundStyle(Theme.textSecondary)
            }
            Picker("Project", selection: item.projectId) {
                Text("Unassigned").tag(String?.none)
                ForEach(projects) { p in
                    Text(p.name).tag(String?.some(p.id))
                }
            }
            .font(Mono.regular(11))
        }
        .padding(.vertical, 2)
    }

    // MARK: - Actions

    private func handlePick(_ result: Result<URL, Error>) {
        switch result {
        case .failure(let e): error = e.localizedDescription
        case .success(let url):
            let needsStop = url.startAccessingSecurityScopedResource()
            defer { if needsStop { url.stopAccessingSecurityScopedResource() } }
            do {
                let text = try String(contentsOf: url, encoding: .utf8)
                guard let parsed = SalesCSV.parse(text) else {
                    error = "No sales rows found. Make sure it's an order export CSV."
                    return
                }
                channel = parsed.channel
                staged = parsed.rows.map { StagedSale(row: $0, projectId: match($0)) }
                error = nil
            } catch {
                self.error = "Couldn't read the file (\(error.localizedDescription))."
            }
        }
    }

    /// Matches a CSV row to a project: exact SKU, then fuzzy item-name, else nil.
    private func match(_ row: SalesCSV.Row) -> String? {
        if !row.sku.isEmpty,
           let bySku = projects.first(where: { !$0.sku.isEmpty && $0.sku.caseInsensitiveCompare(row.sku) == .orderedSame }) {
            return bySku.id
        }
        if !row.itemName.isEmpty, let byName = FuzzyMatch.matchProject(filename: row.itemName, projects: projects) {
            return byName.id
        }
        return nil
    }

    private func commit() {
        let records: [SaleRecord] = staged.map { item in
            let r = item.row
            let rec = SaleRecord()
            rec.projectId = item.projectId
            rec.date = r.date ?? Date()
            rec.channel = channel
            rec.orderId = r.orderId
            rec.itemName = r.itemName
            rec.sku = r.sku
            rec.units = max(1, r.units)
            rec.gross = r.gross
            rec.platformFee = r.platformFee
            rec.shipping = r.shipping
            rec.tax = r.tax
            rec.currency = r.currency
            return rec
        }
        onImport(records)
        dismiss()
    }
}
