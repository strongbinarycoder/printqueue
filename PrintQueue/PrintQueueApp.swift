import SwiftData
import SwiftUI

@main
struct PrintQueueApp: App {
    let modelContainer: ModelContainer
    @State private var printerStore = PrinterStore()

    init() {
        let schema = Schema([
            ProjectModel.self,
            FilamentModel.self,
            AppSettings.self,
            HistoryEntry.self,
            SaleRecord.self,
        ])

        // Local-only when CloudKit can't work, so the app never crashes in CloudKit setup.
        // Triggers: the PQ_LOCAL_ONLY env var (set it to build/run without iCloud, e.g. an
        // unsigned dev build or a fork that hasn't configured a container), or no signed-in
        // iCloud account on the device. A signed build with iCloud available uses sync.
        let forceLocal = ProcessInfo.processInfo.environment["PQ_LOCAL_ONLY"] != nil
        let iCloudAvailable = FileManager.default.ubiquityIdentityToken != nil
        let useCloudKit = !forceLocal && iCloudAvailable

        func makeLocal() -> ModelContainer {
            do { return try ModelContainer(for: schema) }
            catch { fatalError("Could not create local ModelContainer: \(error)") }
        }

        if useCloudKit {
            do {
                let config = ModelConfiguration(
                    schema: schema,
                    isStoredInMemoryOnly: false,
                    cloudKitDatabase: .private("iCloud.com.example.PrintQueue")
                )
                modelContainer = try ModelContainer(for: schema, configurations: [config])
            } catch {
                modelContainer = makeLocal()
            }
        } else {
            modelContainer = makeLocal()
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(printerStore)
                .preferredColorScheme(.dark)
        }
        .modelContainer(modelContainer)
        .commands { PrintQueueCommands() }
    }
}
