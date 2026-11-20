import Foundation
import Testing
@testable import Weightless
import WeightlessCore

private func item(_ name: String, _ toolID: String = "ollama") -> ModelItem {
    ModelItem(name: name, tool: Tool(id: toolID, name: toolID, symbolName: "folder", accent: .gray), format: .gguf,
              sizeBytes: 100, modified: nil, lastUsed: nil, primaryPath: URL(filePath: "/m/\(name)"), webPage: nil)
}

/// Records calls and lets a test hold a scan open until it chooses to finish it.
private actor FakeBackend {
    var items: [ModelItem]
    var deletedModes: [DeleteMode] = []
    var scanCount = 0
    var scanGate: CheckedContinuation<Void, Never>?
    var holdScans = false

    init(_ items: [ModelItem]) { self.items = items }

    func scan() async -> [ModelItem] {
        scanCount += 1
        if holdScans { await withCheckedContinuation { scanGate = $0 } }
        return items
    }
    func delete(_ doomed: [ModelItem], _ mode: DeleteMode) -> [DeleteResult] {
        deletedModes.append(mode)
        items.removeAll { d in doomed.contains { $0.id == d.id } }
        return doomed.map { DeleteResult(item: $0, error: nil, trashed: []) }
    }
    func setHold(_ v: Bool) { holdScans = v }
    func releaseScan() { scanGate?.resume(); scanGate = nil }
    var isScanWaiting: Bool { scanGate != nil }
}

@MainActor
private func makeStore(_ backend: FakeBackend) -> ModelStore {
    let defaults = UserDefaults(suiteName: "test-\(UUID().uuidString)")!
    let services = StoreServices(
        scan: { _, _ in (await backend.scan(), []) },
        delete: { items, mode, _ in await backend.delete(items, mode) },
        restore: { _ in [] },
        volume: { VolumeInfo(name: "Work Disk", total: 1_000, free: 400) })
    return ModelStore(settings: AppSettings(defaults: defaults), services: services)
}

@MainActor @Suite struct DeletionTests {
    @Test func deletionUsesTheModeShownWhenConfirming() async {
        let backend = FakeBackend([item("a")])
        let store = makeStore(backend)
        await store.rescan()
        store.settings.deleteMode = .permanent
        store.requestDelete([item("a").id])
        #expect(store.pendingDeletion?.mode == .permanent)
        store.settings.deleteMode = .trash   // changed in Settings while the dialog is open
        await store.confirmDelete()
        #expect(await backend.deletedModes == [.permanent])
        #expect(store.pendingDeletion == nil)
    }

    @Test func cancellingLeavesEverything() async {
        let backend = FakeBackend([item("a")])
        let store = makeStore(backend)
        await store.rescan()
        store.requestDelete([item("a").id])
        store.cancelDelete()
        #expect(store.pendingDeletion == nil)
        #expect(await backend.deletedModes.isEmpty)
    }

    @Test func actionsOnlyTouchVisibleSelection() async {
        let backend = FakeBackend([item("a", "ollama"), item("b", "huggingface")])
        let store = makeStore(backend)
        await store.rescan()
        store.selection = [item("a", "ollama").id, item("b", "huggingface").id]
        store.query.toolID = "ollama"
        #expect(store.actionableSelection == [item("a", "ollama").id])
    }

    @Test func deleteIsOnlyOfferedWithAVisibleSelection() async {
        let store = makeStore(FakeBackend([item("a")]))
        await store.rescan()
        #expect(!store.canDelete)
        store.selection = [item("a").id]
        #expect(store.canDelete)
    }

    @Test func dropOnTrashDeletesAtOnceWhenUndoIsPossible() async {
        let backend = FakeBackend([item("a")])
        let store = makeStore(backend)
        await store.rescan()
        store.settings.deleteMode = .trash
        await store.dropOnTrash([item("a").id])
        #expect(await backend.deletedModes == [.trash])
        #expect(store.pendingDeletion == nil)
    }

    @Test func dropOnTrashAsksFirstWhenDeletionIsPermanent() async {
        let backend = FakeBackend([item("a")])
        let store = makeStore(backend)
        await store.rescan()
        store.settings.deleteMode = .permanent
        await store.dropOnTrash([item("a").id])
        #expect(await backend.deletedModes.isEmpty)
        #expect(store.pendingDeletion?.mode == .permanent)
    }
}

@MainActor @Suite struct ConcurrencyTests {
    @Test func scanInFlightDoesNotResurrectDeletedItems() async throws {
        let backend = FakeBackend([item("a"), item("b")])
        let store = makeStore(backend)
        await store.rescan()
        store.requestDelete([item("a").id])
        await backend.setHold(true)
        let scan = Task { await store.rescan() }
        while !(await backend.isScanWaiting) { await Task.yield() }
        let deletion = Task { await store.confirmDelete() }
        await backend.setHold(false)
        await backend.releaseScan()
        await scan.value
        await deletion.value
        await store.waitUntilIdle()
        #expect(store.items.map(\.name) == ["b"])
    }

    @Test func rescanRequestedDuringScanRunsAgain() async {
        let backend = FakeBackend([item("a")])
        let store = makeStore(backend)
        await backend.setHold(true)
        let first = Task { await store.rescan() }
        while !(await backend.isScanWaiting) { await Task.yield() }
        _ = await backend.delete([item("a")], .trash)   // disk changes behind the app's back
        let second = Task { await store.rescan() }
        await backend.setHold(false)
        await backend.releaseScan()
        await first.value
        await second.value
        await store.waitUntilIdle()
        #expect(store.items.isEmpty)
    }
}

@MainActor @Suite struct NavigationTests {
    @Test func choosingAllModelsClearsTheToolFilter() async {
        let store = makeStore(FakeBackend([item("a", "ollama")]))
        store.sidebarSelection = .tool("ollama")
        #expect(store.query.toolID == "ollama")
        store.sidebarSelection = .all
        #expect(store.query.toolID == nil)
        #expect(store.sidebarSelection == .all)
    }

    @Test func titleAndSubtitleFollowTheFilter() async {
        let store = makeStore(FakeBackend([item("a", "ollama"), item("b", "lm")]))
        await store.rescan()
        #expect(store.title == "All Models")
        store.sidebarSelection = .tool("ollama")
        #expect(store.title == "ollama")
        #expect(store.subtitle == "1 model · \(DiskSize.format(100))")
    }

    @Test func storageBarUsesTheDisksRealName() async {
        let store = makeStore(FakeBackend([]))
        await store.rescan()
        #expect(store.volume.name == "Work Disk")
    }

    @Test func copiesNamesInTableOrderOnePerLine() async {
        let store = makeStore(FakeBackend([item("b"), item("a")]))
        await store.rescan()
        store.sortOrder = [KeyPathComparator(\ModelItem.name)]
        #expect(store.names(of: [item("a").id, item("b").id]) == "a\nb")
    }
}

@MainActor @Suite struct UserFolderTests {
    @Test func addingAndRemovingAFolderRescans() async {
        let backend = FakeBackend([])
        let store = makeStore(backend)
        let folder = URL(filePath: "/Volumes/Models")
        await store.addFolder(folder)
        #expect(store.settings.userFolders == [folder])
        await store.removeFolder(folder)
        #expect(store.settings.userFolders.isEmpty)
        #expect(await backend.scanCount == 2)
    }
}

@MainActor @Suite struct SettingsTests {
    @Test func deleteCommandMatchesFinderWording() {
        #expect(DeleteMode.trash.commandTitle == "Move to Trash")
        #expect(DeleteMode.permanent.commandTitle == "Delete Permanently…")
    }

    @Test func minimumSizeOffersAShortListThatIncludesTheDefault() {
        let settings = AppSettings(defaults: UserDefaults(suiteName: "test-\(UUID().uuidString)")!)
        #expect(AppSettings.minSizeChoices == [50, 100, 250, 500, 1_000, 2_000, 5_000])
        #expect(settings.minSizeMB == AppSettings.defaultMinSizeMB)
        #expect(settings.minSizeBytes == Int64(AppSettings.defaultMinSizeMB) * 1_000_000)
    }

    @Test func savedMinimumSizeOutsideTheListSnapsToNearestChoice() {
        let defaults = UserDefaults(suiteName: "test-\(UUID().uuidString)")!
        defaults.set(730, forKey: "minSizeMB")
        #expect(AppSettings(defaults: defaults).minSizeMB == 500)
    }
}
