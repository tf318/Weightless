import SwiftUI
import WeightlessCore

struct SettingsView: View {
    @Bindable var settings: AppSettings
    let scannedLocations: [ScannedLocation]

    var body: some View {
        Form {
            Section("When deleting") {
                Picker("Deleted models", selection: $settings.deleteMode) {
                    Text("Move to Trash (can undo)").tag(DeleteMode.trash)
                    Text("Delete permanently").tag(DeleteMode.permanent)
                }
                .pickerStyle(.radioGroup)
            }
            Section {
                Picker("Hide models smaller than", selection: $settings.minSizeMB) {
                    ForEach(AppSettings.minSizeChoices, id: \.self) { mb in
                        Text(DiskSize.format(Int64(mb) * 1_000_000)).tag(mb)
                    }
                }
            } footer: {
                Text("Rescan to apply.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Extra folders to scan") {
                if settings.customFolders.isEmpty {
                    Text("No extra folders yet. Add an external drive or any other folder that holds models.").foregroundStyle(.secondary)
                }
                ForEach(settings.customFolders, id: \.self) { url in
                    HStack {
                        Label(url.path, systemImage: "folder").lineLimit(1).truncationMode(.middle)
                        Spacer()
                        Button("Remove", systemImage: "minus.circle") { settings.removeCustomFolder(url) }
                            .labelStyle(.iconOnly).buttonStyle(.borderless)
                    }
                }
                Button("Add Folder…", systemImage: "plus") { addFolder() }
            }
            Section("Locations scanned") {
                ForEach(scannedLocations, id: \.url) { loc in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(loc.name)
                            Text(loc.url.path).font(.caption).foregroundStyle(.secondary)
                                .lineLimit(1).truncationMode(.middle)
                        }
                        Spacer()
                        Button("Reveal", systemImage: "arrow.right.circle") {
                            NSWorkspace.shared.activateFileViewerSelecting([loc.url])
                        }
                        .labelStyle(.iconOnly).buttonStyle(.borderless)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 520, height: 560)
    }

    private func addFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        if panel.runModal() == .OK, let url = panel.url { settings.addCustomFolder(url) }
    }
}
