import SwiftUI
import SwiftData

@main
struct PrintQueueApp: App {
    let modelContainer: ModelContainer
    @State private var printerStore = PrinterStore()

    init() {
        do {
            let schema = Schema([
                ProjectModel.self,
                FilamentModel.self,
                AppSettings.self,
                HistoryEntry.self,
            ])
            let config = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: false,
                cloudKitDatabase: .private("iCloud.com.example.PrintQueue")
            )
            modelContainer = try ModelContainer(for: schema, configurations: [config])
        } catch {
            // Fall back to local-only if CloudKit not configured.
            do {
                let schema = Schema([
                    ProjectModel.self,
                    FilamentModel.self,
                    AppSettings.self,
                    HistoryEntry.self,
                ])
                modelContainer = try ModelContainer(for: schema)
            } catch {
                fatalError("Could not create ModelContainer: \(error)")
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(printerStore)
                .preferredColorScheme(.dark)
        }
        .modelContainer(modelContainer)
    }
}
