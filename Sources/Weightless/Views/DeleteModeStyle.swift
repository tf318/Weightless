import SwiftUI
import WeightlessCore

/// How each delete mode is worded and shown, defined once for menus, buttons and dialogs.
extension DeleteMode {
    /// Follows Finder, which calls ⌘⌫ "Move to Trash".
    var commandTitle: String { self == .trash ? "Move to Trash" : "Delete Permanently…" }
    var confirmTitle: String { self == .trash ? "Move to Trash" : "Delete Permanently" }
    var settingsLabel: String { self == .trash ? "Move to Trash (can undo)" : "Delete permanently" }
    var explanation: String {
        self == .trash
            ? "Moves to the Trash. Press ⌘Z, or use Put Back in Finder, to restore. Empty the Trash to free the space."
            : "Permanently deletes the files. This can’t be undone."
    }
    var symbol: String { self == .trash ? "trash" : "exclamationmark.triangle.fill" }
}
