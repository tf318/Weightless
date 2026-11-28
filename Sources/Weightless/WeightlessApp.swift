import SwiftUI
import WeightlessCore

@main
struct WeightlessApp: App {
    @State private var store = ModelStore()
    @State private var updates = Updates.live
    @FocusedValue(\.modelActions) private var actions

    var body: some Scene {
        Window("Weightless", id: "main") {
            ContentView(store: store)
        }
        .windowToolbarStyle(.unified)
        .defaultSize(width: 1240, height: 760)   // room for the sidebar plus every column at its ideal width
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Weightless") { showAboutPanel() }
                Button("Check for Updates…") {
                    Task {
                        await updates.check()
                        if let result = updates.result { UpdateAlert.show(result, currentVersion: updates.currentVersion) }
                    }
                }
                    .disabled(updates.isChecking)
            }
            CommandGroup(replacing: .help) {
                Button("Weightless Help") { NSWorkspace.shared.open(Self.projectURL) }
                Button("Release Notes") { NSWorkspace.shared.open(Self.projectURL.appending(path: "releases")) }
                Divider()
                Button("Report a Problem…") { NSWorkspace.shared.open(Self.projectURL.appending(path: "issues")) }
            }
            CommandGroup(after: .newItem) {
                Button("Add Folder…") { actions?.addFolder() }
                    .keyboardShortcut("o")
                    .disabled(actions == nil)
            }
            CommandMenu("Models") {
                Button("Rescan") { actions?.rescan() }
                    .keyboardShortcut("r")
                    .disabled(actions == nil)
                Button(actions?.deleteTitle ?? DeleteMode.trash.commandTitle) { actions?.deleteSelected?() }
                    .keyboardShortcut(.delete, modifiers: .command)
                    .disabled(actions?.deleteSelected == nil)
            }
        }

        Settings {
            SettingsView(store: store)
        }
    }

    static let projectURL = URL(string: "https://github.com/tf318/Weightless")!

    /// The standard About panel, plus a link to the project.
    private func showAboutPanel() {
        let credits = NSMutableAttributedString(
            string: "Free and open source under the MIT licence.\n",
            attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor])
        credits.append(NSAttributedString(
            string: "github.com/tf318/Weightless",
            attributes: [.font: NSFont.systemFont(ofSize: 11), .link: Self.projectURL]))
        let centred = NSMutableParagraphStyle()
        centred.alignment = .center
        credits.addAttribute(.paragraphStyle, value: centred, range: NSRange(location: 0, length: credits.length))
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
        NSApp.activate()
    }
}
