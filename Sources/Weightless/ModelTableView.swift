import SwiftUI
import WeightlessCore

struct ModelTableView: View {
    @Bindable var store: ModelStore
    let onDelete: (Set<ModelItem.ID>) -> Void

    private static let staleInterval: TimeInterval = 90 * 24 * 3600

    var body: some View {
        Table(store.filteredItems, selection: $store.selection, sortOrder: $store.sortOrder) {
            TableColumn("Name", value: \.name) { item in
                HStack(spacing: 8) {
                    Image(systemName: SourceStyle.symbol(for: item.sourceID))
                        .foregroundStyle(SourceStyle.tint(for: item.sourceID))
                        .frame(width: 18)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.name).lineLimit(1).truncationMode(.middle)
                        if let note = item.note {
                            Text(note).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .help(item.primaryPath.path)
            }
            .width(min: 200, ideal: 320)

            TableColumn("Source", value: \.sourceName) { Text($0.sourceName).foregroundStyle(.secondary) }
                .width(min: 90, ideal: 110)

            TableColumn("Format", value: \.format.rawValue) { FormatBadge(format: $0.format) }
                .width(min: 90, ideal: 100)

            TableColumn("Size", value: \.sizeBytes) { item in
                Text(DiskSize.format(item.sizeBytes)).monospacedDigit()
                    .lineLimit(1)
                    .fixedSize()
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .width(min: 90, ideal: 100, max: 140)

            TableColumn("Last Used", value: \.lastUsedSortKey) { item in
                LastUsedCell(date: item.lastUsed, staleAfter: Self.staleInterval)
            }
            .width(min: 150, ideal: 190)
        }
        .contextMenu(forSelectionType: ModelItem.ID.self) { ids in
            if !ids.isEmpty {
                Button("Reveal in Finder", systemImage: "folder") { reveal(ids) }
                Button("Copy Path", systemImage: "doc.on.doc") { copyPaths(ids) }
                Divider()
                Button(store.settings.deleteMode == .trash ? "Move to Trash…" : "Delete Permanently…",
                       systemImage: "trash", role: .destructive) { onDelete(ids) }
            }
        } primaryAction: { ids in
            reveal(ids)
        }
        .onKeyPress(.space) {
            guard !store.actionableSelection.isEmpty else { return .ignored }
            reveal(store.actionableSelection)
            return .handled
        }
        .onDeleteCommand { onDelete(store.actionableSelection) }
    }

    private func urls(_ ids: Set<ModelItem.ID>) -> [URL] {
        store.items.filter { ids.contains($0.id) }.map(\.primaryPath)
    }

    private func reveal(_ ids: Set<ModelItem.ID>) {
        NSWorkspace.shared.activateFileViewerSelecting(urls(ids))
    }

    private func copyPaths(_ ids: Set<ModelItem.ID>) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(urls(ids).map(\.path).joined(separator: "\n"), forType: .string)
    }
}

private extension ModelItem {
    var lastUsedSortKey: Date { lastUsed ?? .distantPast }
}

struct FormatBadge: View {
    let format: ModelFormat
    var body: some View {
        Text(format.displayName)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 7).padding(.vertical, 2)
            .background(.quaternary, in: Capsule())
    }
}

struct LastUsedCell: View {
    let date: Date?
    let staleAfter: TimeInterval

    var body: some View {
        HStack(spacing: 6) {
            if let date {
                Text(date, format: .relative(presentation: .named)).foregroundStyle(.secondary)
                if Date.now.timeIntervalSince(date) > staleAfter {
                    Text("Unused 3+ mo")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.orange)
                        .padding(.horizontal, 6).padding(.vertical, 1)
                        .background(.orange.opacity(0.15), in: Capsule())
                }
            } else {
                Text("—").foregroundStyle(.tertiary)
            }
        }
        .help("This date is approximate. It shows when the files were last read.")
    }
}
