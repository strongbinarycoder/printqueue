import SwiftData
import SwiftUI

/// Lists sliced files on the printer (via PrusaLink) and lets the user pick which to add as
/// Queued project cards. Fields are parsed from the slicer filename; filament grams are left
/// blank (they aren't in the listing) and fill in from actuals once the print runs.
struct ImportFromPrinterSheet: View {
    let settings: AppSettings
    /// Filenames already imported, so we can mark/skip duplicates.
    let existingFilenames: Set<String>
    let onImport: ([ProjectModel]) -> Void

    @Environment(PrinterStore.self) private var printer
    @Environment(\.dismiss) private var dismiss

    @State private var files: [PrusaLinkFileNode] = []
    @State private var selected: Set<String> = []
    @State private var thumbnails: [String: Data] = [:]
    @State private var loading = true
    @State private var importing = false
    @State private var error: String?

    private var importable: [PrusaLinkFileNode] {
        files.filter { !existingFilenames.contains($0.name) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if loading {
                    ProgressView("Reading printer storage...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let error {
                    errorView(error)
                } else if files.isEmpty {
                    ContentUnavailableView("No files", systemImage: "tray", description: Text("No sliced files found on the printer."))
                } else {
                    fileList
                }
            }
            .background(Theme.bg)
            .navigationTitle("Import from Printer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    if importing {
                        ProgressView()
                    } else {
                        Button("Add \(selected.count > 0 ? "(\(selected.count))" : "")") { importSelected() }
                            .bold()
                            .disabled(selected.isEmpty)
                    }
                }
            }
        }
        .task { await load() }
    }

    private var fileList: some View {
        List {
            if !importable.isEmpty {
                Section {
                    Button(selected.count == importable.count ? "Deselect all" : "Select all") {
                        if selected.count == importable.count { selected.removeAll() }
                        else { selected = Set(importable.map { $0.name }) }
                    }
                    .font(Mono.medium(12))
                }
            }
            Section {
                ForEach(files) { file in
                    row(file)
                }
            } footer: {
                Text("Print time, material, nozzle, and layer height are read from the slicer filename. Filament weight fills in after the print runs.")
            }
        }
        .listStyle(.insetGrouped)
    }

    private func row(_ file: PrusaLinkFileNode) -> some View {
        let already = existingFilenames.contains(file.name)
        let parsed = SlicerFilename.parse(file.label)
        let isOn = selected.contains(file.name)
        return Button {
            guard !already else { return }
            if isOn { selected.remove(file.name) } else { selected.insert(file.name) }
        } label: {
            HStack(spacing: 12) {
                thumb(file)
                VStack(alignment: .leading, spacing: 3) {
                    Text(parsed.name)
                        .font(Mono.semibold(13))
                        .foregroundStyle(already ? Theme.textMuted : Theme.text)
                        .lineLimit(1)
                    HStack(spacing: 6) {
                        if let m = parsed.material { tag(m) }
                        if let mins = parsed.minutes { tag(Fmt.minutes(mins)) }
                        if let lh = parsed.layerHeight { tag("\(lh.clean)mm") }
                    }
                }
                Spacer()
                if already {
                    Text("ADDED").font(Mono.bold(8)).tracking(1.5).foregroundStyle(Theme.textDim)
                } else {
                    Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isOn ? Theme.purple : Theme.textDim)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(already)
    }

    @ViewBuilder
    private func thumb(_ file: PrusaLinkFileNode) -> some View {
        if let data = thumbnails[file.name], let img = UIImage(data: data) {
            Image(uiImage: img).resizable().scaledToFit()
                .frame(width: 40, height: 40)
                .clipShape(RoundedRectangle(cornerRadius: 4))
        } else {
            RoundedRectangle(cornerRadius: 4)
                .fill(Theme.surface)
                .frame(width: 40, height: 40)
                .overlay(Image(systemName: "cube").font(.system(size: 14)).foregroundStyle(Theme.textDim))
        }
    }

    private func tag(_ text: String) -> some View {
        Text(text)
            .font(Mono.medium(9))
            .foregroundStyle(Theme.textSecondary)
            .padding(.horizontal, 5).padding(.vertical, 1)
            .background(Theme.bgRaised)
            .clipShape(RoundedRectangle(cornerRadius: 2))
    }

    private func errorView(_ msg: String) -> some View {
        ContentUnavailableView {
            Label("Couldn't reach printer", systemImage: "wifi.slash")
        } description: {
            Text(msg)
        } actions: {
            Button("Retry") { Task { await load() } }
        }
    }

    private func load() async {
        loading = true
        error = nil
        switch await printer.listFiles(settings: settings) {
        case .success(let nodes):
            files = nodes.sorted { ($0.m_timestamp ?? 0) > ($1.m_timestamp ?? 0) }
            loading = false
            await loadThumbnails()
        case .failure(let e):
            error = e.localizedDescription
            loading = false
        }
    }

    private func loadThumbnails() async {
        for file in files {
            guard let path = file.refs?.thumbnail else { continue }
            if let data = await printer.fetchThumbnail(path: path, settings: settings) {
                thumbnails[file.name] = data
            }
        }
    }

    private func importSelected() {
        let chosen = files.filter { selected.contains($0.name) }
        importing = true
        Task {
            var projects: [ProjectModel] = []
            for file in chosen {
                let parsed = SlicerFilename.parse(file.label)
                let p = ProjectModel(name: parsed.name, status: .queued)
                p.gcodeFilename = file.name
                if let lh = parsed.layerHeight { p.layerHeight = lh }
                if let mins = parsed.minutes { p.printMinutes = mins }
                if let mat = parsed.material { p.filamentType = mat }
                // Pull real filament grams from the bgcode header (idle files only; the
                // printer blocks downloads for a file while it's printing).
                if let dl = file.refs?.download,
                   let grams = await printer.fetchFilamentGrams(path: dl, settings: settings) {
                    p.gramsEstimate = grams
                }
                projects.append(p)
            }
            await MainActor.run {
                onImport(projects)
                importing = false
                dismiss()
            }
        }
    }
}

private extension Double {
    /// "0.2" not "0.2000"; drops a trailing ".0".
    var clean: String {
        self == rounded() ? String(Int(self)) : String(self)
    }
}
