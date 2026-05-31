import Foundation
import SwiftData

/// A single sale line imported from a marketplace CSV (Etsy/Shopify/Amazon/etc) or entered by hand.
/// Many SaleRecords can attribute to one project; net profit is summed across them. CloudKit-safe:
/// all stored properties have defaults and there are no unique constraints.
@Model
final class SaleRecord {
    var id: String = UUID().uuidString
    /// The project this sale fulfilled. Nil when a CSV row couldn't be matched (awaiting assignment).
    var projectId: String?

    var date: Date = Date()
    var channel: String = ""            // "Etsy", "Shopify", "Amazon", "Manual", ...
    var orderId: String = ""
    var itemName: String = ""
    var sku: String = ""

    var units: Int = 1
    var gross: Double = 0               // item subtotal the buyer paid (before fees)
    var platformFee: Double = 0         // transaction/processing/listing fees
    var shipping: Double = 0            // shipping charged/paid
    var tax: Double = 0                 // sales tax collected (usually pass-through; excluded from profit)
    var currency: String = "USD"

    init() {}

    /// Revenue counted toward profit: gross + shipping collected, minus platform fees. Tax is
    /// excluded (it's remitted, not income). Print cost is subtracted separately by the analytics.
    var netRevenue: Double { gross + shipping - platformFee }
}
