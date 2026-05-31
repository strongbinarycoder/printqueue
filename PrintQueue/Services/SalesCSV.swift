import Foundation

/// Parses marketplace order CSV exports into SaleRecord-shaped rows. No backend: the user exports
/// a CSV from Etsy/Shopify/Amazon and imports the file. Column names vary by channel, so we map
/// known header aliases to fields and auto-detect the channel from the header row.
enum SalesCSV {
    /// One parsed sale line, before it's matched to a project and turned into a SaleRecord.
    struct Row {
        var date: Date?
        var orderId: String = ""
        var itemName: String = ""
        var sku: String = ""
        var units: Int = 1
        var gross: Double = 0
        var platformFee: Double = 0
        var shipping: Double = 0
        var tax: Double = 0
        var currency: String = "USD"
    }

    struct ParseResult {
        var channel: String
        var rows: [Row]
        var unmappedHeaders: [String]
    }

    /// Field -> list of header aliases (lowercased, matched case-insensitively). Covers Etsy
    /// "Order Items"/"Orders", Shopify, and Amazon export header variations.
    private static let aliases: [String: [String]] = [
        "date":     ["sale date", "order date", "date", "created at", "purchase date", "payment date"],
        "orderId":  ["order id", "order number", "order #", "name", "amazon order id", "transaction id"],
        "itemName": ["item name", "title", "product title", "listing title", "lineitem name", "item title", "product name"],
        "sku":      ["sku", "lineitem sku", "product sku", "variant sku", "seller sku"],
        "units":    ["quantity", "qty", "lineitem quantity", "number of items"],
        "gross":    ["item total", "price", "lineitem price", "item subtotal", "product sales", "item price", "subtotal"],
        "fee":      ["transaction fee", "fees", "lineitem discount", "selling fees", "fba fees", "commission", "card processing fees"],
        "shipping": ["shipping", "shipping cost", "shipping price", "delivery price", "shipping credits"],
        "tax":      ["sales tax", "tax", "vat", "item tax", "taxes"],
        "currency": ["currency", "currency code"],
    ]

    /// Parses CSV text into rows. Returns nil if there's no header or no data rows.
    static func parse(_ text: String) -> ParseResult? {
        let records = parseCSV(text)
        guard records.count >= 2 else { return nil }
        let headers = records[0].map { $0.trimmingCharacters(in: .whitespaces) }
        let lowerHeaders = headers.map { $0.lowercased() }

        // Resolve each field to a column index by alias.
        func col(_ field: String) -> Int? {
            guard let names = aliases[field] else { return nil }
            for name in names {
                if let i = lowerHeaders.firstIndex(of: name) { return i }
            }
            return nil
        }
        let map: [String: Int?] = Dictionary(uniqueKeysWithValues: aliases.keys.map { ($0, col($0)) })

        let channel = detectChannel(lowerHeaders)
        var rows: [Row] = []
        for rec in records.dropFirst() {
            if rec.allSatisfy({ $0.trimmingCharacters(in: .whitespaces).isEmpty }) { continue }
            func val(_ field: String) -> String {
                guard let i = map[field] ?? nil, i < rec.count else { return "" }
                return rec[i].trimmingCharacters(in: .whitespaces)
            }
            var r = Row()
            r.date = parseDate(val("date"))
            r.orderId = val("orderId")
            r.itemName = val("itemName")
            r.sku = val("sku")
            r.units = Int(val("units")) ?? 1
            r.gross = money(val("gross"))
            r.platformFee = abs(money(val("fee")))
            r.shipping = money(val("shipping"))
            r.tax = money(val("tax"))
            let cur = val("currency"); if !cur.isEmpty { r.currency = cur }
            // Skip rows with no usable content (no item and no money).
            if r.itemName.isEmpty && r.sku.isEmpty && r.gross == 0 { continue }
            rows.append(r)
        }
        guard !rows.isEmpty else { return nil }

        let mappedHeaderIndices = Set(map.values.compactMap { $0 })
        let unmapped = headers.enumerated().filter { !mappedHeaderIndices.contains($0.offset) }.map { $0.element }
        return ParseResult(channel: channel, rows: rows, unmappedHeaders: unmapped)
    }

    private static func detectChannel(_ lowerHeaders: [String]) -> String {
        let h = Set(lowerHeaders)
        let joined = lowerHeaders.joined(separator: "|")
        if joined.contains("lineitem") || h.contains("financial status") { return "Shopify" }
        if joined.contains("amazon") || h.contains("seller sku") { return "Amazon" }
        // Etsy: distinctive "Sale Date" + "Transaction Fee" / "Listing Title" combo.
        if joined.contains("etsy") || h.contains("listing title")
            || (h.contains("sale date") && h.contains("transaction fee")) { return "Etsy" }
        return "Import"
    }

    // MARK: - Value parsing

    /// Strips currency symbols, thousands separators, and parentheses-negatives from a money string.
    static func money(_ s: String) -> Double {
        if s.isEmpty { return 0 }
        var t = s
        let negative = t.contains("(") && t.contains(")")
        t = t.filter { $0.isNumber || $0 == "." || $0 == "-" }
        let v = Double(t) ?? 0
        return negative ? -abs(v) : v
    }

    static func parseDate(_ s: String) -> Date? {
        if s.isEmpty { return nil }
        let fmts = ["yyyy-MM-dd", "MM/dd/yyyy", "M/d/yyyy", "yyyy-MM-dd HH:mm:ss", "MM/dd/yy", "yyyy-MM-dd'T'HH:mm:ssZ"]
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        for f in fmts {
            df.dateFormat = f
            if let d = df.date(from: s) { return d }
        }
        // ISO8601 fallback
        return ISO8601DateFormatter().date(from: s)
    }

    // MARK: - RFC-4180-ish CSV tokenizer (handles quoted fields, embedded commas/newlines, "" escapes)

    static func parseCSV(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var field = ""
        var record: [String] = []
        var inQuotes = false
        let chars = Array(text)
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if inQuotes {
                if c == "\"" {
                    if i + 1 < chars.count && chars[i + 1] == "\"" { field.append("\""); i += 1 }
                    else { inQuotes = false }
                } else { field.append(c) }
            } else {
                switch c {
                case "\"": inQuotes = true
                case ",": record.append(field); field = ""
                case "\n", "\r":
                    if c == "\r" && i + 1 < chars.count && chars[i + 1] == "\n" { i += 1 }
                    record.append(field); field = ""
                    rows.append(record); record = []
                default: field.append(c)
                }
            }
            i += 1
        }
        // Flush trailing field/record.
        if !field.isEmpty || !record.isEmpty {
            record.append(field)
            rows.append(record)
        }
        return rows
    }
}
