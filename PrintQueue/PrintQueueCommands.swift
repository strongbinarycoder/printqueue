import SwiftUI

/// Menu-bar actions, posted as notifications so the relevant view can react. On Mac (Catalyst)
/// and iPad these appear in the menu bar with keyboard shortcuts; on iPhone there's no menu bar
/// so they're simply inert (the in-app buttons cover the same actions).
extension Notification.Name {
    static let pqNewPrint = Notification.Name("pq.newPrint")
    static let pqImportFromPrinter = Notification.Name("pq.importFromPrinter")
    static let pqRefreshPrinter = Notification.Name("pq.refreshPrinter")
}

struct PrintQueueCommands: Commands {
    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Print") { NotificationCenter.default.post(name: .pqNewPrint, object: nil) }
                .keyboardShortcut("n", modifiers: .command)
            Button("Import from Printer...") { NotificationCenter.default.post(name: .pqImportFromPrinter, object: nil) }
                .keyboardShortcut("i", modifiers: [.command, .shift])
        }
        CommandMenu("Printer") {
            Button("Refresh Status") { NotificationCenter.default.post(name: .pqRefreshPrinter, object: nil) }
                .keyboardShortcut("r", modifiers: .command)
        }
    }
}
