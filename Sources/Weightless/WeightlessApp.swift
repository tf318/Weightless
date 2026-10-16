import SwiftUI

@main
struct WeightlessApp: App {
    @State private var store = ModelStore()
    @FocusedValue(\.modelActions) private var actions

    var body: some Scene {
        Window("Weightless", id: "main") {
            ContentView(store: store)
        }
        .windowToolbarStyle(.unified)
        .defaultSize(width: 1240, height: 760)   // room for the sidebar plus every column at its ideal width
        .commands {
            CommandGroup(after: .newItem) {
                Button("Add Folder…") { actions?.addFolder() }
                    .keyboardShortcut("o")
                    .disabled(actions == nil)
            }
            CommandMenu("Models") {
                Button("Rescan") { actions?.rescan() }
                    .keyboardShortcut("r")
                    .disabled(actions == nil)
                Button("Delete Selected…") { actions?.deleteSelected?() }
                    .keyboardShortcut(.delete, modifiers: .command)
                    .disabled(actions?.deleteSelected == nil)
            }
        }

        Settings {
            SettingsView(settings: store.settings, scannedLocations: store.scannedLocations)
        }
    }
}
