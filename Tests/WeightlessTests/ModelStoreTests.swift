import Foundation
import Testing
@testable import Weightless
import WeightlessCore

private func item(_ name: String, _ source: String = "ollama") -> ModelItem {
    ModelItem(name: name, tool: Tool(id: source, name: source, symbolName: "folder", accent: .gray), format: .gguf, sizeBytes: 100,
              modified: nil, lastUsed: nil, primaryPath: URL(filePath: "/m/\(name)"), deletion: .paths([]), webPage: nil)
}

/// Records calls and lets a test hold a scan open until it chooses to finish it.
private actor FakeBackend {
    var items: [ModelItem]
    var deletedModes: [DeleteMode] = []
    var deletedNames: [String] = []
    var scanGate: CheckedContinuation<Void, Never>?
    var holdScans = false

    init(_ items: [ModelItem]) { self.items = items }

    func scan() async -> [ModelItem] {
        if holdScans { await withCheckedContinuation { scanGate = $0 } }
        return items
    }
    func delete(_ doomed: [ModelItem], _ mode: DeleteMode) -> [DeleteResult] {
        deletedModes.append(mode)
        deletedNames += doomed.map(\.name)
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
        delete: { items, mode in await backend.delete(items, mode) },
        restore: { _ in [] },
        volume: { VolumeInfo(name: "Work Disk", total: 1_000, free: 400) })
    return ModelStore(settings: AppSettings(defaults: defaults), services: services)
}

@MainActor @Suite struct ModelStoreTests {
    @Test func deleteUsesTheModeTheUserConfirmed() async {
        let backend = FakeBackend([item("a")])
        let store = makeStore(backend)
        await store.rescan()
        store.settings.deleteMode = .trash
        _ = await store.delete([item("a").id], mode: .permanent)
        #expect(await backend.deletedModes == [.permanent])
    }

    @Test func actionsOnlyTouchVisibleSelection() async {
        let backend = FakeBackend([item("a", "ollama"), item("b", "huggingface")])
        let store = makeStore(backend)
        await store.rescan()
        store.selection = [item("a", "ollama").id, item("b", "huggingface").id]
        store.toolFilter = "ollama"
        #expect(store.actionableSelection == [item("a", "ollama").id])
    }

    @Test func scanInFlightDoesNotResurrectDeletedItems() async throws {
        let backend = FakeBackend([item("a"), item("b")])
        let store = makeStore(backend)
        await store.rescan()
        await backend.setHold(true)
        let scan = Task { await store.rescan() }
        while !(await backend.isScanWaiting) { await Task.yield() }
        let deletion = Task { await store.delete([item("a").id], mode: .trash) }
        await backend.setHold(false)
        await backend.releaseScan()
        await scan.value
        _ = await deletion.value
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

@MainActor @Suite struct SidebarSelectionTests {
    @Test func choosingAllModelsClearsTheSourceFilter() async {
        let store = makeStore(FakeBackend([item("a", "ollama")]))
        store.sidebarSelection = .tool("ollama")
        #expect(store.toolFilter == "ollama")
        store.sidebarSelection = .all
        #expect(store.toolFilter == nil)
        #expect(store.sidebarSelection == .all)
    }
}

@MainActor @Suite struct TrashDropTests {
    @Test func dropOnTrashDeletesAtOnceWhenUndoIsPossible() {
        let store = makeStore(FakeBackend([]))
        store.settings.deleteMode = .trash
        #expect(store.trashDropAction() == .deleteNow(.trash))
    }

    @Test func dropOnTrashAsksFirstWhenDeletionIsPermanent() {
        let store = makeStore(FakeBackend([]))
        store.settings.deleteMode = .permanent
        #expect(store.trashDropAction() == .confirm(.permanent))
    }
}


@MainActor @Suite struct PolishTests {
    @Test func storageBarUsesTheDisksRealName() async {
        let store = makeStore(FakeBackend([]))
        await store.rescan()
        #expect(store.volume.name == "Work Disk")
    }

    @Test func deleteCommandMatchesFinderWording() {
        let store = makeStore(FakeBackend([]))
        store.settings.deleteMode = .trash
        #expect(store.deleteCommandTitle == "Move to Trash")
        store.settings.deleteMode = .permanent
        #expect(store.deleteCommandTitle == "Delete Permanently…")
    }

    @Test func minimumSizeOffersAShortListThatIncludesTheDefault() {
        let defaults = UserDefaults(suiteName: "test-\(UUID().uuidString)")!
        let settings = AppSettings(defaults: defaults)
        #expect(AppSettings.minSizeChoices == [50, 100, 250, 500, 1_000, 2_000, 5_000])
        #expect(AppSettings.minSizeChoices.contains(settings.minSizeMB))
    }

    @Test func savedMinimumSizeOutsideTheListSnapsToNearestChoice() {
        let defaults = UserDefaults(suiteName: "test-\(UUID().uuidString)")!
        defaults.set(730, forKey: "minSizeMB")
        #expect(AppSettings(defaults: defaults).minSizeMB == 500)
    }
}

@MainActor @Suite struct CopyNameTests {
    @Test func copiesNamesInTableOrderOnePerLine() async {
        let store = makeStore(FakeBackend([item("b"), item("a")]))
        await store.rescan()
        store.sortOrder = [KeyPathComparator(\ModelItem.name)]
        #expect(store.names(of: [item("a").id, item("b").id]) == "a\nb")
    }
}
