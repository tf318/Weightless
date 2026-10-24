import SwiftUI
import AppKit
import WeightlessCore

struct ContentView: View {
    @Bindable var store: ModelStore
    @State private var pendingDeletion: PendingDeletion?
    @State private var errorMessages: [String] = []
    @Environment(\.undoManager) private var undoManager

    var body: some View {
        NavigationSplitView {
            SidebarView(store: store)
        } detail: {
            detail
                .navigationTitle(title)
                .navigationSubtitle(subtitle)
                .searchable(text: $store.searchText, placement: .toolbar, prompt: "Search models")
                .toolbar { toolbar }
        }
        .frame(minWidth: 960, minHeight: 560)
        .sheet(isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } })) {
            if let pending = pendingDeletion {
                DeleteConfirmSheet(items: store.items.filter { pending.ids.contains($0.id) },
                                   mode: pending.mode) { performDelete(pending) }
            }
        }
        .alert("Some items couldn’t be processed", isPresented: Binding(
            get: { !errorMessages.isEmpty }, set: { if !$0 { errorMessages = [] } })) {
            Button("OK") {}
        } message: {
            Text(errorMessages.joined(separator: "\n"))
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
            deleteTitle: store.deleteCommandTitle,
            deleteSelected: store.actionableSelection.isEmpty || store.isBusy ? nil : { requestDelete(store.actionableSelection) },
            addFolder: addFolder))
    }

    @ViewBuilder private var detail: some View {
        if !store.hasScanned {
            ProgressView("Looking for models…").frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if store.items.isEmpty {
            ContentUnavailableView {
                Label("No Models Found", systemImage: "externaldrive.badge.checkmark")
            } description: {
                Text("Nothing over \(store.settings.minSizeMB) MB in the usual places. Add a folder to look somewhere else.")
            } actions: {
                Button("Add Folder…", action: addFolder)
            }
        } else {
            VStack(spacing: 0) {
                StorageBarView(volume: store.volume, modelBytes: store.totalBytes, selectedBytes: store.actionableBytes)
                    .padding([.horizontal, .top], 16).padding(.bottom, 12)
                if store.filteredItems.isEmpty {
                    ContentUnavailableView.search(text: store.searchText)
                } else {
                    ModelTableView(store: store, onDelete: requestDelete, onTrashDrop: handleTrashDrop)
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
                requestDelete(store.actionableSelection)
            } label: {
                Label(store.deleteCommandTitle, systemImage: "trash")
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .disabled(store.actionableSelection.isEmpty || store.isBusy)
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

    private var title: String {
        store.toolFilter.flatMap { id in store.tools.first { $0.id == id }?.tool.name } ?? "All Models"
    }

    private var subtitle: String {
        let items = store.filteredItems
        return "\(items.count) models · \(DiskSize.format(items.reduce(0) { $0 + $1.sizeBytes }))"
    }

    private func requestDelete(_ ids: Set<ModelItem.ID>) {
        guard !ids.isEmpty, !store.isBusy else { return }
        // The mode is fixed now, so the sheet's promise ("can undo" / "permanent") is what happens.
        pendingDeletion = PendingDeletion(ids: ids, mode: store.settings.deleteMode)
    }

    private func handleTrashDrop(_ ids: Set<ModelItem.ID>) {
        let ids = ids.intersection(store.items.map(\.id))
        guard !ids.isEmpty, !store.isBusy else { return }
        switch store.trashDropAction() {
        case .deleteNow(let mode): performDelete(PendingDeletion(ids: ids, mode: mode))
        case .confirm(let mode): pendingDeletion = PendingDeletion(ids: ids, mode: mode)
        }
    }

    private func performDelete(_ pending: PendingDeletion) {
        Task {
            errorMessages = await store.delete(pending.ids, mode: pending.mode)
            if pending.mode == .trash && store.canUndo { registerUndo() }
        }
    }

    /// Hooks into the standard Edit ▸ Undo (⌘Z), so text fields keep their own undo.
    private func registerUndo() {
        guard let undoManager else { return }
        undoManager.removeAllActions(withTarget: store)
        undoManager.registerUndo(withTarget: store) { store in
            Task { @MainActor in errorMessages = await store.undoLastDeletion() }
        }
        undoManager.setActionName("Move to Trash")
    }

    private func undo() {
        undoManager?.removeAllActions(withTarget: store)
        Task { errorMessages = await store.undoLastDeletion() }
    }

    private func addFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Scan Folder"
        if panel.runModal() == .OK, let url = panel.url {
            Task { await store.addFolder(url) }
        }
    }
}

struct PendingDeletion {
    let ids: Set<ModelItem.ID>
    let mode: DeleteMode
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
