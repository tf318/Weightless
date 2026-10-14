import SwiftUI
import AppKit
import ModelCleanupCore

struct ContentView: View {
    @Bindable var store: ModelStore
    @State private var pendingDeletion: Set<ModelItem.ID>?
    @State private var errorMessages: [String] = []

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
        .frame(minWidth: 900, minHeight: 560)
        .sheet(isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } })) {
            if let ids = pendingDeletion {
                DeleteConfirmSheet(items: store.items.filter { ids.contains($0.id) },
                                   mode: store.settings.deleteMode) { performDelete(ids) }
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
            deleteSelected: store.selection.isEmpty ? nil : { pendingDeletion = store.selection },
            undo: store.canUndo ? { undo() } : nil,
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
                StorageBarView(modelBytes: store.totalBytes, selectedBytes: store.selectedBytes)
                    .padding([.horizontal, .top], 16).padding(.bottom, 12)
                if store.filteredItems.isEmpty {
                    ContentUnavailableView.search(text: store.searchText)
                } else {
                    ModelTableView(store: store) { pendingDeletion = $0 }
                }
                footer
            }
        }
    }

    private var footer: some View {
        HStack {
            if store.selection.isEmpty {
                Text("Select models to free up space").foregroundStyle(.secondary)
            } else {
                Text("\(store.selection.count) selected · \(DiskSize.format(store.selectedBytes))")
                    .monospacedDigit()
            }
            Spacer()
            Button(role: .destructive) {
                pendingDeletion = store.selection
            } label: {
                Label(store.settings.deleteMode == .trash ? "Move to Trash…" : "Delete…", systemImage: "trash")
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .disabled(store.selection.isEmpty)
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
        store.sourceFilter.flatMap { id in store.sources.first { $0.id == id }?.name } ?? "All Models"
    }

    private var subtitle: String {
        let items = store.filteredItems
        return "\(items.count) models · \(DiskSize.format(items.reduce(0) { $0 + $1.sizeBytes }))"
    }

    private func performDelete(_ ids: Set<ModelItem.ID>) {
        Task {
            let errors = await store.delete(ids)
            errorMessages = errors
        }
    }

    private func undo() {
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

/// Menu-bar commands routed to the active window.
struct ModelActions {
    let rescan: () -> Void
    let deleteSelected: (() -> Void)?
    let undo: (() -> Void)?
    let addFolder: () -> Void
}

struct ModelActionsKey: FocusedValueKey { typealias Value = ModelActions }

extension FocusedValues {
    var modelActions: ModelActions? {
        get { self[ModelActionsKey.self] }
        set { self[ModelActionsKey.self] = newValue }
    }
}
