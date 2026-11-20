import AppKit

/// Asks you to choose a folder for Weightless to scan.
@MainActor
enum FolderPicker {
    static func choose() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Scan Folder"
        return panel.runModal() == .OK ? panel.url : nil
    }
}
