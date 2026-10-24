import Foundation
import Observation
import WeightlessCore

/// User preferences, persisted in UserDefaults.
@MainActor @Observable
final class AppSettings {
    private let defaults: UserDefaults

    var customFolders: [URL] { didSet { defaults.set(customFolders.map(\.path), forKey: "customFolders") } }
    var minSizeMB: Int { didSet { defaults.set(minSizeMB, forKey: "minSizeMB") } }
    var deleteMode: DeleteMode { didSet { defaults.set(deleteMode.rawValue, forKey: "deleteMode") } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        customFolders = (defaults.stringArray(forKey: "customFolders") ?? []).map { URL(filePath: $0) }
        minSizeMB = Self.nearestChoice(to: defaults.object(forKey: "minSizeMB") as? Int ?? 100)
        deleteMode = DeleteMode(rawValue: defaults.string(forKey: "deleteMode") ?? "") ?? .trash
    }

    /// The sizes offered in Settings, in megabytes.
    static let minSizeChoices = [50, 100, 250, 500, 1_000, 2_000, 5_000]

    static func nearestChoice(to megabytes: Int) -> Int {
        minSizeChoices.min { abs($0 - megabytes) < abs($1 - megabytes) } ?? 100
    }

    func addCustomFolder(_ url: URL) {
        guard !customFolders.contains(url) else { return }
        customFolders.append(url)
    }

    func removeCustomFolder(_ url: URL) {
        customFolders.removeAll { $0 == url }
    }
}
