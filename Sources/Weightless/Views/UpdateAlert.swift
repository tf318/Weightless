import AppKit

/// Shows the result of Check for Updates in a standard Mac alert window. It is separate from
/// the main window's alerts, so the two can never block each other.
@MainActor
enum UpdateAlert {
    static func show(_ result: Updates.Result, currentVersion: String) {
        let alert = NSAlert()
        switch result {
        case .available(let release):
            alert.messageText = "Weightless \(release.version) is available"
            let notes = release.notes.count > 600 ? release.notes.prefix(600) + "…" : Substring(release.notes)
            alert.informativeText = "You have version \(currentVersion).\n\n\(notes)"
            alert.addButton(withTitle: "Download")
            alert.addButton(withTitle: "Later")
            if alert.runModal() == .alertFirstButtonReturn { NSWorkspace.shared.open(release.download) }
        case .upToDate(let version):
            alert.messageText = "You’re up to date"
            alert.informativeText = "Weightless \(version) is the newest version."
            alert.runModal()
        case .failed(let reason):
            alert.alertStyle = .warning
            alert.messageText = "Couldn’t check for updates"
            alert.informativeText = reason
            alert.runModal()
        }
    }
}
