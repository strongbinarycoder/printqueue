import SwiftData
import SwiftUI

struct BoardView: View {
    let settings: AppSettings
    @Environment(\.modelContext) private var ctx
    @Query private var projects: [ProjectModel]
    @Query private var filaments: [FilamentModel]
    @Query private var allSales: [SaleRecord]
    @State private var editing: ProjectModel?
    @State private var creating = false
    @State private var importing = false
    /// Column currently hovered during a drag, for highlight feedback.
    @State private var dropTarget: ProjectStatus?

    private func projects(in status: ProjectStatus) -> [ProjectModel] {
        projects.filter { $0.status == status }.sorted { $0.priority < $1.priority }
    }

    private func filament(for project: ProjectModel) -> FilamentModel? {
        guard let id = project.filamentId else { return nil }
        return filaments.first { $0.id == id }
    }

    private func sales(for project: ProjectModel) -> [SaleRecord] {
        allSales.filter { $0.projectId == project.id }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                ForEach(ProjectStatus.allCases) { status in
                    let group = projects(in: status)
                    KanbanSection(status: status, count: group.count, isDropTarget: dropTarget == status) {
                        if group.isEmpty {
                            Text("EMPTY")
                                .font(Mono.bold(9)).tracking(2)
                                .foregroundStyle(Theme.textDim)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 24)
                                .background(Theme.surface.opacity(0.5))
                                .overlay(RoundedRectangle(cornerRadius: 3).stroke(Theme.border, style: StrokeStyle(lineWidth: 1, dash: [4])))
                                .clipShape(RoundedRectangle(cornerRadius: 3))
                        } else {
                            ForEach(group) { p in
                                ProjectCard(project: p, filament: filament(for: p), settings: settings, sales: sales(for: p))
                                    .onTapGesture { editing = p }
                                    .draggable(p.id) {
                                        // Lightweight drag preview.
                                        ProjectCard(project: p, filament: filament(for: p), settings: settings, sales: sales(for: p))
                                            .frame(width: 280)
                                            .opacity(0.9)
                                    }
                                    .contextMenu {
                                        ForEach(ProjectStatus.allCases.filter { $0 != p.status }) { other in
                                            Button("Move to \(other.label)") { move(p, to: other) }
                                        }
                                        Divider()
                                        Button("Duplicate") { duplicate(p) }
                                        Button("Delete", role: .destructive) {
                                            ctx.delete(p); try? ctx.save()
                                        }
                                    }
                            }
                        }
                    }
                    .dropDestination(for: String.self) { ids, _ in
                        handleDrop(ids, to: status)
                    } isTargeted: { hovering in
                        dropTarget = hovering ? status : (dropTarget == status ? nil : dropTarget)
                    }
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 32)
            .readableWidth()
        }
        .background(Theme.bg)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { creating = true } label: { Label("New Print", systemImage: "plus") }
                    Button { importing = true } label: { Label("Import from Printer", systemImage: "square.and.arrow.down") }
                } label: {
                    Label("Add", systemImage: "plus")
                }
            }
        }
        .sheet(item: $editing) { proj in
            ProjectEditSheet(project: proj, filaments: filaments, settings: settings, onSave: { try? ctx.save() },
                             onDelete: { ctx.delete(proj); try? ctx.save() })
        }
        .sheet(isPresented: $creating) {
            let p = ProjectModel(name: "New project")
            let _ = (ctx.insert(p))
            ProjectEditSheet(project: p, filaments: filaments, settings: settings) { try? ctx.save() }
        }
        .sheet(isPresented: $importing) {
            ImportFromPrinterSheet(
                settings: settings,
                existingFilenames: Set(projects.compactMap { $0.gcodeFilename })
            ) { imported in
                for p in imported { ctx.insert(p) }
                try? ctx.save()
            }
        }
        // Mac/iPad menu-bar commands (cmd-N, cmd-shift-I).
        .onReceive(NotificationCenter.default.publisher(for: .pqNewPrint)) { _ in creating = true }
        .onReceive(NotificationCenter.default.publisher(for: .pqImportFromPrinter)) { _ in importing = true }
    }

    /// Moves a single project to a new status, stamping completion when entering Done.
    private func move(_ p: ProjectModel, to status: ProjectStatus) {
        p.status = status
        if status == .done && p.completedAt == nil { p.completedAt = Date() }
        try? ctx.save()
    }

    /// Handles a drag-and-drop of project ids into `status`. Returns true if anything changed.
    private func handleDrop(_ ids: [String], to status: ProjectStatus) -> Bool {
        var changed = false
        for id in ids {
            guard let p = projects.first(where: { $0.id == id }), p.status != status else { continue }
            p.status = status
            if status == .done && p.completedAt == nil { p.completedAt = Date() }
            changed = true
        }
        if changed { try? ctx.save() }
        return changed
    }

    private func duplicate(_ p: ProjectModel) {
        let copy = ProjectModel(name: "\(p.name) (copy)", status: .queued)
        copy.priority = p.priority
        copy.filamentId = p.filamentId
        copy.filamentName = p.filamentName
        copy.filamentType = p.filamentType
        copy.filamentColorHex = p.filamentColorHex
        copy.gramsEstimate = p.gramsEstimate; copy.printMinutes = p.printMinutes
        copy.layerHeight = p.layerHeight; copy.walls = p.walls
        copy.infill = p.infill; copy.infillPattern = p.infillPattern
        copy.topBottom = p.topBottom; copy.supports = p.supports
        copy.supportType = p.supportType; copy.overhangThreshold = p.overhangThreshold
        copy.brim = p.brim; copy.ironing = p.ironing
        copy.salePrice = p.salePrice; copy.laborMinutes = p.laborMinutes; copy.laborRate = p.laborRate
        copy.notes = p.notes
        ctx.insert(copy)
        try? ctx.save()
    }
}

private struct KanbanSection<Content: View>: View {
    let status: ProjectStatus
    let count: Int
    var isDropTarget: Bool = false
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                StatusDot(color: Theme.statusColor(status), pulse: status == .printing, size: 8)
                Text(status.label.uppercased())
                    .font(Mono.bold(10)).tracking(2)
                    .foregroundStyle(Theme.text)
                Spacer()
                Text("\(count)")
                    .font(Mono.medium(11))
                    .foregroundStyle(Theme.textMuted)
            }
            .padding(.bottom, 6)
            .overlay(alignment: .bottom) {
                Rectangle().fill(Theme.border).frame(height: 1)
            }
            content
        }
        .padding(12)
        .background(isDropTarget ? Theme.statusColor(status).opacity(0.08) : Theme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .stroke(isDropTarget ? Theme.statusColor(status).opacity(0.6) : Theme.border,
                        style: StrokeStyle(lineWidth: isDropTarget ? 1.5 : 1, dash: isDropTarget ? [5] : []))
        )
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .animation(.easeInOut(duration: 0.15), value: isDropTarget)
    }
}
