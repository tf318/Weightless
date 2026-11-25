import SwiftUI

/// Shows the result of Check for Updates as a standard alert.
struct UpdateAlert: ViewModifier {
    @Bindable var updates: Updates

    func body(content: Content) -> some View {
        content.alert(title, isPresented: Binding(get: { updates.result != nil }, set: { if !$0 { updates.result = nil } }),
                      presenting: updates.result) { result in
            if case .available(let release) = result {
                Button("Download") { NSWorkspace.shared.open(release.download) }
                Button("Later", role: .cancel) {}
            } else {
                Button("OK") {}
            }
        } message: { result in
            Text(message(for: result))
        }
    }

    private var title: String {
        switch updates.result {
        case .available(let release): "Weightless \(release.version) is available"
        case .upToDate: "You’re up to date"
        case .failed: "Couldn’t check for updates"
        case nil: ""
        }
    }

    private func message(for result: Updates.Result) -> String {
        switch result {
        case .available(let release):
            let notes = release.notes.count > 600 ? release.notes.prefix(600) + "…" : Substring(release.notes)
            return "You have version \(updates.currentVersion).\n\n\(notes)"
        case .upToDate(let version): return "Weightless \(version) is the newest version."
        case .failed(let reason): return reason
        }
    }
}
