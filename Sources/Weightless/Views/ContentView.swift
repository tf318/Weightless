import SwiftUI
import AppKit
import WeightlessCore

struct ContentView: View {
    @Bindable var store: ModelStore
    @Environment(\.undoManager) private var undoManager

    var body: some View {
        NavigationSplitView {
            SidebarView(store: store)
        } detail: {
            detail
                .navigationTitle(store.title)
                .navigationSubtitle(store.subtitle)
                .searchable(text: $store.query.searchText, placement: .toolbar, prompt: "Search models")
                .toolbar { toolbar }
        }
        .frame(minWidth: 960, minHeight: 560)
        .sheet(isPresented: Binding(get: { store.pendingDeletion != nil }, set: { if !$0 { store.cancelDelete() } })) {
            if let pending = store.pendingDeletion {
                DeleteConfirmSheet(items: store.items.filter { pending.ids.contains($0.id) }, mode: pending.mode,
                                   onConfirm: { run { await store.confirmDelete() } },
                                   onCancel: store.cancelDelete)
            }
        }
        .alert("Some items couldn’t be processed", isPresented: Binding(
            get: { !store.errors.isEmpty }, set: { if !$0 { store.errors = [] } })) {
            Button("OK") {}
        } message: {
            Text(store.errors.joined(separator: "\n"))
        }
        .overlay(alignment: .bottom) {
            if let toast = store.toast {
                ToastView(message: toast, onUndo: store.canUndo ? { undo() } : nil)
                    .padding(.bottom, 64)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.35), value: store.toast)
        .task { if !store.hasScanned { await store.rescan() } }
        .focusedSceneValue(\.modelActions, ModelActions(
            rescan: { Task { await store.rescan() } },
            deleteTitle: store.settings.deleteMode.commandTitle,
            deleteSelected: store.canDelete ? { store.requestDelete(store.actionableSelection) } : nil,
            addFolder: addFolder))
    }

    @ViewBuilder private var detail: some View {
        if !store.hasScanned {
            ProgressView("Looking for models…").frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if store.items.isEmpty {
            ContentUnavailableView {
                Label("No Models Found", systemImage: "externaldrive.badge.checkmark")
            } description: {
                Text("Nothing over \(DiskSize.format(store.settings.minSizeBytes)) in the usual places. Add a folder to look somewhere else.")
            } actions: {
                Button("Add Folder…", action: addFolder)
            }
        } else {
            VStack(spacing: 0) {
                StorageBarView(volume: store.volume, modelBytes: store.items.totalBytes, selectedBytes: store.actionableBytes)
                    .padding([.horizontal, .top], 16).padding(.bottom, 12)
                if store.filteredItems.isEmpty {
                    ContentUnavailableView.search(text: store.query.searchText)
                } else {
                    ModelTableView(store: store, onTrashDrop: { ids in run { await store.dropOnTrash(ids) } })
                }
                footer
            }
        }
    }

    private var footer: some View {
        HStack {
            if store.actionableSelection.isEmpty {
                Text("Select models to free up space").foregroundStyle(.secondary)
            } else {
                Text("\(store.actionableSelection.count) selected · \(DiskSize.format(store.actionableBytes))")
                    .monospacedDigit()
            }
            Spacer()
            Button(role: .destructive) {
                store.requestDelete(store.actionableSelection)
            } label: {
                Label(store.settings.deleteMode.commandTitle, systemImage: "trash")
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .disabled(!store.canDelete)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItemGroup {
            Button(action: addFolder) { Label("Add Folder", systemImage: "folder.badge.plus") }
                .help("Scan another folder")
            Button { Task { await store.rescan() } } label: {
                if store.isScanning {
                    ProgressView().controlSize(.small)
                } else {
                    Label("Rescan", systemImage: "arrow.clockwise")
                }
            }
            .help("Rescan (⌘R)")
            .disabled(store.isScanning)
        }
    }

    /// Runs a deletion, then offers it in Edit ▸ Undo when it can be undone.
    private func run(_ deletion: @escaping @MainActor () async -> Void) {
        Task {
            await deletion()
            if store.canUndo { registerUndo() }
        }
    }

    /// Hooks into the standard Edit ▸ Undo (⌘Z), so text fields keep their own undo.
    private func registerUndo() {
        guard let undoManager else { return }
        undoManager.removeAllActions(withTarget: store)
        undoManager.registerUndo(withTarget: store) { store in
            Task { @MainActor in await store.undoLastDeletion() }
        }
        undoManager.setActionName(DeleteMode.trash.confirmTitle)
    }

    private func undo() {
        undoManager?.removeAllActions(withTarget: store)
        Task { await store.undoLastDeletion() }
    }

    private func addFolder() {
        if let url = FolderPicker.choose() { Task { await store.addFolder(url) } }
    }
}

/// Menu-bar commands routed to the active window.
struct ModelActions {
    let rescan: () -> Void
    let deleteTitle: String
    let deleteSelected: (() -> Void)?
    let addFolder: () -> Void
}

struct ModelActionsKey: FocusedValueKey { typealias Value = ModelActions }

extension FocusedValues {
    var modelActions: ModelActions? {
        get { self[ModelActionsKey.self] }
        set { self[ModelActionsKey.self] = newValue }
    }
}
