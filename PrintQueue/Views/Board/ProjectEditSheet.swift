import SwiftUI

struct ProjectEditSheet: View {
    @Bindable var project: ProjectModel
    let filaments: [FilamentModel]
    let settings: AppSettings
    let onSave: () -> Void

    /// Called when the user deletes this project, so the parent can remove it from the store.
    var onDelete: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var ctx
    @State private var confirmDelete = false

    private let infillPatterns = ["grid", "gyroid", "cubic", "lightning", "honeycomb", "triangular", "concentric"]
    private let supportTypes = ["organic", "grid", "snug"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Project") {
                    TextField("Name", text: $project.name)
                    Picker("Status", selection: $project.statusRaw) {
                        ForEach(ProjectStatus.allCases) { Text($0.label).tag($0.rawValue) }
                    }
                    Stepper("Priority \(project.priority)", value: $project.priority, in: 1 ... 99)
                }

                Section("Filament") {
                    Picker("Spool", selection: Binding(
                        get: { project.filamentId ?? filaments.first?.id ?? "" },
                        set: { newId in
                            if let f = filaments.first(where: { $0.id == newId }) {
                                project.filamentId = f.id
                                project.filamentName = f.name
                                project.filamentType = f.type
                                project.filamentColorHex = f.colorHex
                            }
                        }
                    )) {
                        ForEach(filaments) { f in
                            Text("\(f.brand) \(f.name) · \(f.type)").tag(f.id)
                        }
                    }
                }

                Section("Estimates") {
                    HStack { Text("Grams"); Spacer(); TextField("g", value: $project.gramsEstimate, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                    HStack { Text("Print time"); Spacer(); TextField("min", value: $project.printMinutes, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                }

                Section("Slicer") {
                    HStack { Text("Layer height"); Spacer(); TextField("mm", value: $project.layerHeight, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                    Stepper("Perimeters \(project.walls)", value: $project.walls, in: 1 ... 20)
                    Stepper("Top/bottom \(project.topBottom)", value: $project.topBottom, in: 0 ... 20)
                    HStack { Text("Infill %"); Spacer(); TextField("%", value: $project.infill, format: .number).keyboardType(.numberPad).multilineTextAlignment(.trailing) }
                    Picker("Infill pattern", selection: $project.infillPattern) {
                        ForEach(infillPatterns, id: \.self) { Text($0).tag($0) }
                    }
                    Toggle("Supports", isOn: $project.supports)
                    if project.supports {
                        Picker("Support type", selection: $project.supportType) {
                            ForEach(supportTypes, id: \.self) { Text($0).tag($0) }
                        }
                        Stepper("Overhang \(project.overhangThreshold)°", value: $project.overhangThreshold, in: 0 ... 90, step: 5)
                    }
                    Toggle("Brim", isOn: $project.brim)
                    Toggle("Ironing", isOn: $project.ironing)
                }

                Section {
                    HStack { Text("Sale price"); Spacer(); TextField(settings.currency, value: $project.salePrice, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                    HStack { Text("Labor minutes"); Spacer(); TextField("min", value: $project.laborMinutes, format: .number).keyboardType(.numberPad).multilineTextAlignment(.trailing) }
                    HStack { Text("Labor rate"); Spacer(); TextField("\(settings.currency)/h", value: $project.laborRate, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                    HStack {
                        Text("SKU")
                        Spacer()
                        TextField("listing SKU", text: $project.sku)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .multilineTextAlignment(.trailing)
                    }
                } header: {
                    Text("Revenue")
                } footer: {
                    Text("Sale price is used until you import real sales. SKU matches imported Etsy/Shopify/Amazon sales rows to this project automatically.")
                }

                Section("Notes") {
                    TextEditor(text: $project.notes).frame(minHeight: 80)
                }

                Section("PrusaLink match") {
                    TextField("Gcode filename", text: Binding(get: { project.gcodeFilename ?? "" }, set: { project.gcodeFilename = $0.isEmpty ? nil : $0 }))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Section {
                    Button(role: .destructive) { confirmDelete = true } label: {
                        Label("Delete Project", systemImage: "trash")
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .confirmationDialog("Delete this project?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let onDelete { onDelete() } else { ctx.delete(project); try? ctx.save() }
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            }
            .navigationTitle(project.name.isEmpty ? "New Project" : "Edit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { onSave(); dismiss() }.bold()
                }
            }
        }
    }
}
