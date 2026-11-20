import Foundation
import Observation
import WeightlessCore

/// Your preferences, saved between launches.
@MainActor @Observable
final class AppSettings {
    private enum Key {
        static let userFolders = "userFolders", minSizeMB = "minSizeMB", deleteMode = "deleteMode"
    }
    private let defaults: UserDefaults

    /// Folders you added for Weightless to scan, such as one on an external drive.
    private(set) var userFolders: [URL] { didSet { defaults.set(userFolders.map(\.path), forKey: Key.userFolders) } }
    var minSizeMB: Int { didSet { defaults.set(minSizeMB, forKey: Key.minSizeMB) } }
    var deleteMode: DeleteMode { didSet { defaults.set(deleteMode.rawValue, forKey: Key.deleteMode) } }

    /// The sizes offered in Settings, in megabytes.
    static let minSizeChoices = [50, 100, 250, 500, 1_000, 2_000, 5_000]
    static let defaultMinSizeMB = 100

    var minSizeBytes: Int64 { Self.bytes(megabytes: minSizeMB) }

    static func bytes(megabytes: Int) -> Int64 { Int64(megabytes) * 1_000_000 }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        userFolders = (defaults.stringArray(forKey: Key.userFolders) ?? []).map { URL(filePath: $0) }
        minSizeMB = Self.nearestChoice(to: defaults.object(forKey: Key.minSizeMB) as? Int ?? Self.defaultMinSizeMB)
        deleteMode = DeleteMode(rawValue: defaults.string(forKey: Key.deleteMode) ?? "") ?? .trash
    }

    static func nearestChoice(to megabytes: Int) -> Int {
        minSizeChoices.min { abs($0 - megabytes) < abs($1 - megabytes) } ?? defaultMinSizeMB
    }

    func addUserFolder(_ url: URL) {
        let url = url.standardizedFileURL
        guard !userFolders.contains(url) else { return }
        userFolders.append(url)
    }

    func removeUserFolder(_ url: URL) {
        userFolders.removeAll { $0 == url.standardizedFileURL }
    }
}
