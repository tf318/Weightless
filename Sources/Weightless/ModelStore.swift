import Foundation
import Observation
import WeightlessCore

/// Single owner of app state. Views read from it and send user intents to it.
/// Disk operations run one at a time, in order, so a scan can never undo the effect of a delete.
@MainActor @Observable
final class ModelStore {
    private(set) var items: [ModelItem] = []
    private(set) var isScanning = false
    private(set) var isBusy = false
    private(set) var hasScanned = false
    private(set) var scannedLocations: [ScannedLocation] = []
    private(set) var lastDeletion: [DeleteResult] = []
    private(set) var toast: String?

    var searchText = ""
    var sourceFilter: String?            // nil = all sources
    var selection: Set<ModelItem.ID> = []
    var sortOrder = [KeyPathComparator(\ModelItem.sizeBytes, order: .reverse)]

    let settings: AppSettings
    private let services: StoreServices
    private var queueTail: Task<Void, Never>?
    private var scanTask: Task<Void, Never>?
    private var rescanRequested = false
    private var toastTask: Task<Void, Never>?

    init(settings: AppSettings = AppSettings(), services: StoreServices = .live) {
        self.settings = settings
        self.services = services
    }

    /// The sidebar's selection. "All Models" needs a real value, because a list ignores clicks
    /// on a row whose tag is nil.
    var sidebarSelection: SidebarItem {
        get { sourceFilter.map(SidebarItem.source) ?? .all }
        set {
            if case .source(let id) = newValue { sourceFilter = id } else { sourceFilter = nil }
        }
    }

    // MARK: Derived state

    var query: ModelQuery { ModelQuery(searchText: searchText, sourceID: sourceFilter) }
    var filteredItems: [ModelItem] { query.apply(to: items).sorted(using: sortOrder) }
    /// Selected rows the user can currently see — the only ones actions may touch.
    var actionableSelection: Set<ModelItem.ID> { query.visibleSelection(selection, in: items) }
    var actionableBytes: Int64 { items.filter { actionableSelection.contains($0.id) }.reduce(0) { $0 + $1.sizeBytes } }

    var sources: [SourceSummary] {
        Dictionary(grouping: items, by: \.sourceID).map { id, group in
            SourceSummary(id: id, name: group[0].sourceName, count: group.count,
                          bytes: group.reduce(0) { $0 + $1.sizeBytes })
        }.sorted { $0.bytes > $1.bytes }
    }

    var totalBytes: Int64 { items.reduce(0) { $0 + $1.sizeBytes } }
    var canUndo: Bool { !isBusy && lastDeletion.contains { !$0.trashed.isEmpty } }

    /// What to do when models are dragged onto the Dock's Trash. Like Finder, it acts at once
    /// when the deletion can be undone, and asks first when it can't.
    func trashDropAction() -> TrashDropAction {
        let mode = settings.deleteMode
        return mode == .trash ? .deleteNow(mode) : .confirm(mode)
    }

    // MARK: Intents

    /// Rescans disk. If a scan is already running, it runs once more when finished.
    func rescan() async {
        if let running = scanTask {
            rescanRequested = true
            await running.value
            return
        }
        let task = Task { await enqueue { await self.runScans() } }
        scanTask = task
        await task.value
        scanTask = nil
    }

    /// Deletes the given items with the mode the user confirmed. Returns error messages.
    func delete(_ ids: Set<ModelItem.ID>, mode: DeleteMode) async -> [String] {
        await enqueue {
            let doomed = self.items.filter { ids.contains($0.id) }
            guard !doomed.isEmpty else { return [] }
            let results = await self.services.delete(doomed, mode)
            self.applyDeletion(results, mode: mode)
            return results.compactMap { r in r.error.map { "\(r.item.name): \($0)" } }
        }
    }

    /// Restores the last trashed batch. Returns error messages.
    func undoLastDeletion() async -> [String] {
        let errors: [String] = await enqueue {
            let batch = self.lastDeletion
            self.lastDeletion = []
            self.dismissToast()
            return await self.services.restore(batch)
        }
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

    /// Waits for all queued disk operations to finish.
    func waitUntilIdle() async {
        while let tail = queueTail {
            await tail.value
            if queueTail == tail { break }
        }
    }

    // MARK: Private

    /// Runs `operation` after every previously queued operation has finished.
    private func enqueue<T: Sendable>(_ operation: @escaping @MainActor () async -> T) async -> T {
        let previous = queueTail
        let task = Task { @MainActor in
            await previous?.value
            self.isBusy = true
            let result = await operation()
            self.isBusy = false
            return result
        }
        queueTail = Task { _ = await task.value }
        return await task.value
    }

    private func runScans() async {
        isScanning = true
        repeat {
            rescanRequested = false
            let minSize = Int64(settings.minSizeMB) * 1_000_000
            let (found, locations) = await services.scan(settings.customFolders, minSize)
            items = found
            scannedLocations = locations
        } while rescanRequested
        selection.formIntersection(items.map(\.id))
        if let filter = sourceFilter, !items.contains(where: { $0.sourceID == filter }) { sourceFilter = nil }
        isScanning = false
        hasScanned = true
    }

    private func applyDeletion(_ results: [DeleteResult], mode: DeleteMode) {
        let succeeded = Set(results.filter { $0.error == nil }.map(\.item.id))
        items.removeAll { succeeded.contains($0.id) }
        selection.subtract(succeeded)
        lastDeletion = results
        let freed = results.filter { $0.error == nil }.reduce(Int64(0)) { $0 + $1.item.sizeBytes }
        if freed > 0 {
            showToast(mode == .trash ? "Moved \(DiskSize.format(freed)) to Trash" : "Freed \(DiskSize.format(freed))")
        }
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

enum TrashDropAction: Equatable {
    case deleteNow(DeleteMode)
    case confirm(DeleteMode)
}

enum SidebarItem: Hashable {
    case all
    case source(String)
}

struct SourceSummary: Identifiable, Hashable {
    let id: String
    let name: String
    let count: Int
    let bytes: Int64
}
