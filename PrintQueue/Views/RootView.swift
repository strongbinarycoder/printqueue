import SwiftUI
import SwiftData

enum Tab: String, CaseIterable, Identifiable {
    case board, analytics, filaments, printer, settings
    var id: String { rawValue }
    var label: String {
        switch self {
        case .board: return "Board"
        case .analytics: return "Analytics"
        case .filaments: return "Filaments"
        case .printer: return "Printer"
        case .settings: return "Settings"
        }
    }
    var systemImage: String {
        switch self {
        case .board: return "rectangle.3.group"
        case .analytics: return "chart.bar.xaxis"
        case .filaments: return "circle.grid.3x3.fill"
        case .printer: return "printer"
        case .settings: return "gearshape"
        }
    }
}

struct RootView: View {
    @Environment(\.modelContext) private var ctx
    @Environment(PrinterStore.self) private var printer

    @Query private var settingsArr: [AppSettings]
    @Query private var projects: [ProjectModel]
    @Query private var filaments: [FilamentModel]

    @State private var tab: Tab = .board
    @State private var seeded = false
    @State private var scannedSpool: ScannedSpool?

    var body: some View {
        TabView(selection: $tab) {
            ForEach(Tab.allCases) { t in
                NavigationStack {
                    content(for: t)
                        .navigationTitle(t.label)
                        .toolbar { toolbarContent }
                }
                .tag(t)
                .tabItem { Label(t.label, systemImage: t.systemImage) }
            }
        }
        .tint(Theme.purple)
        .task { ensureSeeded() }
        .onChange(of: settingsArr) { _, _ in restartPolling() }
        .onOpenURL { handleDeepLink($0) }
    }

    private func handleDeepLink(_ url: URL) {
        guard let spool = ScannedSpool.parse(url) else { return }
        tab = .filaments
        scannedSpool = spool
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            HStack(spacing: 8) {
                StatusDot(
                    color: printer.isConnected ? Theme.printerStateColor(printer.state) : Theme.textDim,
                    pulse: printer.state == "PRINTING",
                    size: 7
                )
                Text(printer.state)
                    .font(Mono.semibold(9))
                    .tracking(2)
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Theme.surface)
            .overlay(RoundedRectangle(cornerRadius: 3).stroke(Theme.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 3))
        }
    }

    @ViewBuilder
    private func content(for tab: Tab) -> some View {
        let s = settings
        switch tab {
        case .board:     BoardView(settings: s)
        case .analytics: AnalyticsView(settings: s)
        case .filaments: FilamentsView(settings: s, scannedSpool: $scannedSpool)
        case .printer:   PrinterView(settings: s)
        case .settings:  SettingsView(settings: s)
        }
    }

    private var settings: AppSettings {
        if let s = settingsArr.first { return s }
        let s = AppSettings()
        ctx.insert(s)
        try? ctx.save()
        return s
    }

    private func ensureSeeded() {
        guard !seeded else { return }
        seeded = true
        if filaments.isEmpty {
            for f in Defaults.seedFilaments() { ctx.insert(f) }
        }
        if projects.isEmpty {
            for p in Defaults.seedProjects() { ctx.insert(p) }
        }
        if settingsArr.isEmpty {
            ctx.insert(AppSettings())
        }
        try? ctx.save()
        restartPolling()
    }

    private func restartPolling() {
        printer.start(settings: settings)
    }
}
