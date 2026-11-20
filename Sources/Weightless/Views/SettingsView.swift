import SwiftUI
import WeightlessCore

struct SettingsView: View {
    @Bindable var store: ModelStore
    private var settings: AppSettings { store.settings }

    var body: some View {
        Form {
            Section("When deleting") {
                Picker("Deleted models", selection: Bindable(settings).deleteMode) {
                    ForEach([DeleteMode.trash, .permanent], id: \.self) { Text($0.settingsLabel).tag($0) }
                }
                .pickerStyle(.radioGroup)
            }
            Section {
                Picker("Hide models smaller than", selection: Bindable(settings).minSizeMB) {
                    ForEach(AppSettings.minSizeChoices, id: \.self) { mb in
                        Text(DiskSize.format(AppSettings.bytes(megabytes: mb))).tag(mb)
                    }
                }
            } footer: {
                Text("Rescan to apply.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Your folders") {
                if settings.userFolders.isEmpty {
                    Text("No extra folders yet. Add an external drive or any other folder that holds models.").foregroundStyle(.secondary)
                }
                ForEach(settings.userFolders, id: \.self) { url in
                    HStack {
                        Label(url.path, systemImage: "folder").lineLimit(1).truncationMode(.middle)
                        Spacer()
                        Button("Remove", systemImage: "minus.circle") { Task { await store.removeFolder(url) } }
                            .labelStyle(.iconOnly).buttonStyle(.borderless)
                    }
                }
                Button("Add Folder…", systemImage: "plus") {
                    if let url = FolderPicker.choose() { Task { await store.addFolder(url) } }
                }
            }
            Section("Locations scanned") {
                ForEach(store.scannedLocations, id: \.url) { loc in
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
}
