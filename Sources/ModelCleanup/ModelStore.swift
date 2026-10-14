import Foundation
import Observation
import ModelCleanupCore

/// Single owner of app state. Views read from it and send user intents to it.
@MainActor @Observable
final class ModelStore {
    private(set) var items: [ModelItem] = []
    private(set) var isScanning = false
    private(set) var hasScanned = false
    private(set) var scannedLocations: [(name: String, url: URL)] = []
    private(set) var lastDeletion: [DeleteResult] = []
    private(set) var toast: String?

    var searchText = ""
    var sourceFilter: String?            // nil = all sources
    var selection: Set<ModelItem.ID> = []
    var sortOrder = [KeyPathComparator(\ModelItem.sizeBytes, order: .reverse)]

    let settings: AppSettings
    private var toastTask: Task<Void, Never>?

    init(settings: AppSettings = AppSettings()) { self.settings = settings }

    // MARK: Derived state

    var filteredItems: [ModelItem] {
        items
            .filter { sourceFilter == nil || $0.sourceID == sourceFilter }
            .filter { searchText.isEmpty || $0.name.localizedCaseInsensitiveContains(searchText)
                || $0.sourceName.localizedCaseInsensitiveContains(searchText) }
            .sorted(using: sortOrder)
    }

    var sources: [SourceSummary] {
        Dictionary(grouping: items, by: \.sourceID).map { id, group in
            SourceSummary(id: id, name: group[0].sourceName, count: group.count,
                          bytes: group.reduce(0) { $0 + $1.sizeBytes })
        }.sorted { $0.bytes > $1.bytes }
    }

    var selectedItems: [ModelItem] { items.filter { selection.contains($0.id) } }
    var selectedBytes: Int64 { selectedItems.reduce(0) { $0 + $1.sizeBytes } }
    var totalBytes: Int64 { items.reduce(0) { $0 + $1.sizeBytes } }
    var canUndo: Bool { lastDeletion.contains { !$0.trashed.isEmpty } }

    // MARK: Intents

    func rescan() async {
        guard !isScanning else { return }
        isScanning = true
        defer { isScanning = false; hasScanned = true }

        let minSize = Int64(settings.minSizeMB) * 1_000_000
        let folders = settings.customFolders
        let (found, locations) = await Task.detached {
            let builtIn = SourceRegistry.builtInSources()
            let custom = SourceRegistry.customSource(folders: folders, excluding: builtIn.flatMap(\.roots))
            let sources = builtIn + [custom]
            let locations = sources.flatMap { s in s.roots.map { (name: s.displayName, url: $0) } }
            return (await Scanner.scan(sources: sources, minSize: minSize), locations)
        }.value

        items = found
        scannedLocations = locations
        selection = selection.intersection(found.map(\.id))
        if let filter = sourceFilter, !found.contains(where: { $0.sourceID == filter }) { sourceFilter = nil }
    }

    /// Deletes the given items. Returns error messages for any that failed.
    func delete(_ ids: Set<ModelItem.ID>) async -> [String] {
        let doomed = items.filter { ids.contains($0.id) }
        let mode = settings.deleteMode
        let results = await Task.detached { Deleter.delete(doomed, mode: mode) }.value

        let succeeded = Set(results.filter { $0.error == nil }.map(\.item.id))
        items.removeAll { succeeded.contains($0.id) }
        selection.subtract(succeeded)
        lastDeletion = results

        let freed = results.filter { $0.error == nil }.reduce(Int64(0)) { $0 + $1.item.sizeBytes }
        if freed > 0 {
            showToast(mode == .trash ? "Moved \(DiskSize.format(freed)) to Trash" : "Freed \(DiskSize.format(freed))")
        }
        return results.compactMap { r in r.error.map { "\(r.item.name): \($0)" } }
    }

    /// Restores the last trashed batch. Returns error messages for anything that couldn't be put back.
    func undoLastDeletion() async -> [String] {
        let batch = lastDeletion
        lastDeletion = []
        let errors = await Task.detached { Deleter.restore(batch) }.value
        dismissToast()
        await rescan()
        return errors
    }

    func addFolder(_ url: URL) async {
        settings.addCustomFolder(url)
        await rescan()
    }

    func dismissToast() {
        toastTask?.cancel()
        toast = nil
    }

    private func showToast(_ message: String) {
        toast = message
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(6))
            guard !Task.isCancelled else { return }
            self?.toast = nil
        }
    }
}

struct SourceSummary: Identifiable, Hashable {
    let id: String
    let name: String
    let count: Int
    let bytes: Int64
}
