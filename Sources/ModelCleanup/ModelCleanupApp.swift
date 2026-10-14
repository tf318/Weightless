import SwiftUI

@main
struct ModelCleanupApp: App {
    @State private var store = ModelStore()
    @FocusedValue(\.modelActions) private var actions

    var body: some Scene {
        Window("Model Cleanup", id: "main") {
            ContentView(store: store)
        }
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(replacing: .undoRedo) {
                Button("Undo Delete") { actions?.undo?() }
                    .keyboardShortcut("z")
                    .disabled(actions?.undo == nil)
            }
            CommandGroup(after: .newItem) {
                Button("Add Folder…") { actions?.addFolder() }
                    .keyboardShortcut("o")
            }
            CommandMenu("Models") {
                Button("Rescan") { actions?.rescan() }
                    .keyboardShortcut("r")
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
