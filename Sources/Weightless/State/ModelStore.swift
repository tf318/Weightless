import Foundation
import Observation
import WeightlessCore

/// The single owner of the app's state. Views show what it holds and send it your actions.
/// Disk work runs one task at a time, in order, so a scan can never undo the effect of a delete.
@MainActor @Observable
final class ModelStore {
    private(set) var items: [ModelItem] = []
    private(set) var isScanning = false
    private(set) var isBusy = false
    private(set) var hasScanned = false
    private(set) var scannedLocations: [ScannedLocation] = []
    private(set) var lastDeletion: [DeleteResult] = []
    private(set) var toast: String?
    private(set) var volume = VolumeInfo.unknown
    /// Models waiting for you to confirm deletion, and the mode the dialog promised.
    private(set) var pendingDeletion: PendingDeletion?
    /// Problems from the last action, shown in an alert. Views clear it when dismissed.
    var errors: [String] = []

    var query = ModelQuery()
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

    // MARK: What the views show

    /// The sidebar's selection. "All Models" needs a real value, because a list ignores clicks
    /// on a row whose tag is nil.
    var sidebarSelection: SidebarItem {
        get { query.toolID.map(SidebarItem.tool) ?? .all }
        set {
            if case .tool(let id) = newValue { query.toolID = id } else { query.toolID = nil }
        }
    }

    var filteredItems: [ModelItem] { query.apply(to: items).sorted(using: sortOrder) }
    /// Selected rows you can see. Actions only ever touch these.
    var actionableSelection: Set<ModelItem.ID> { query.visibleSelection(selection, in: items) }
    var actionableBytes: Int64 { items.filter { actionableSelection.contains($0.id) }.totalBytes }
    var canDelete: Bool { !actionableSelection.isEmpty && !isBusy }
    var canUndo: Bool { !isBusy && lastDeletion.contains { !$0.trashed.isEmpty } }

    /// One summary per tool that found models, largest first.
    var tools: [ToolSummary] {
        Dictionary(grouping: items, by: \.tool).map { tool, group in
            ToolSummary(tool: tool, count: group.count, bytes: group.totalBytes)
        }.sorted { $0.bytes > $1.bytes }
    }

    var title: String {
        query.toolID.flatMap { id in tools.first { $0.id == id }?.tool.name } ?? "All Models"
    }

    var subtitle: String {
        let shown = filteredItems
        return "\(shown.count) \(shown.count == 1 ? "model" : "models") · \(DiskSize.format(shown.totalBytes))"
    }

    /// The names of the given models, one per line, in the order the table shows them.
    func names(of ids: Set<ModelItem.ID>) -> String {
        filteredItems.filter { ids.contains($0.id) }.map(\.name).joined(separator: "\n")
    }

    // MARK: Your actions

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

    /// Asks to delete these models. The delete mode is fixed now, so the dialog's promise
    /// ("can undo" or "permanent") is what happens, even if Settings change meanwhile.
    func requestDelete(_ ids: Set<ModelItem.ID>) {
        let ids = ids.intersection(items.map(\.id))
        guard !ids.isEmpty, !isBusy else { return }
        pendingDeletion = PendingDeletion(ids: ids, mode: settings.deleteMode)
    }

    func cancelDelete() { pendingDeletion = nil }

    /// Deletes the models you confirmed.
    func confirmDelete() async {
        guard let pending = pendingDeletion else { return }
        pendingDeletion = nil
        await delete(pending.ids, mode: pending.mode)
    }

    /// Models dropped on the Dock's Trash. Like Finder, it acts at once when the deletion can
    /// be undone, and asks first when it can't.
    func dropOnTrash(_ ids: Set<ModelItem.ID>) async {
        requestDelete(ids)
        if pendingDeletion?.mode == .trash { await confirmDelete() }
    }

    /// Restores the last batch moved to the Trash.
    func undoLastDeletion() async {
        errors = await enqueue {
            let batch = self.lastDeletion
            self.lastDeletion = []
            self.dismissToast()
            return await self.services.restore(batch)
        }
        await rescan()
    }

    func addFolder(_ url: URL) async {
        settings.addUserFolder(url)
        await rescan()
    }

    func removeFolder(_ url: URL) async {
        settings.removeUserFolder(url)
        await rescan()
    }

    func dismissToast() {
        toastTask?.cancel()
        toast = nil
    }

    /// Waits for all queued disk work to finish.
    func waitUntilIdle() async {
        while let tail = queueTail {
            await tail.value
            if queueTail == tail { break }
        }
    }

    // MARK: Private

    private func delete(_ ids: Set<ModelItem.ID>, mode: DeleteMode) async {
        errors = await enqueue {
            let doomed = self.items.filter { ids.contains($0.id) }
            guard !doomed.isEmpty else { return [] }
            let results = await self.services.delete(doomed, mode, self.settings.userFolders)
            self.applyDeletion(results, mode: mode)
            return results.compactMap { r in r.error.map { "\(r.item.name): \($0)" } }
        }
    }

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
            let (found, locations) = await services.scan(settings.userFolders, settings.minSizeBytes)
            items = found
            scannedLocations = locations
        } while rescanRequested
        volume = services.volume()
        selection.formIntersection(items.map(\.id))
        if let id = query.toolID, !items.contains(where: { $0.tool.id == id }) { query.toolID = nil }
        isScanning = false
        hasScanned = true
    }

    private func applyDeletion(_ results: [DeleteResult], mode: DeleteMode) {
        let succeeded = Set(results.filter { $0.error == nil }.map(\.item.id))
        items.removeAll { succeeded.contains($0.id) }
        selection.subtract(succeeded)
        lastDeletion = results
        volume = services.volume()
        let freed = results.filter { $0.error == nil }.map(\.item).totalBytes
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

struct PendingDeletion: Equatable {
    let ids: Set<ModelItem.ID>
    let mode: DeleteMode
}

enum SidebarItem: Hashable {
    case all
    case tool(Tool.ID)
}

struct ToolSummary: Identifiable, Hashable {
    let tool: Tool
    let count: Int
    let bytes: Int64
    var id: Tool.ID { tool.id }
}
