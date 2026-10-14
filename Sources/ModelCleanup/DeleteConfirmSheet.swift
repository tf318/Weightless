import SwiftUI
import ModelCleanupCore

struct DeleteConfirmSheet: View {
    let items: [ModelItem]
    let mode: DeleteMode
    let onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss

    private var total: Int64 { items.reduce(0) { $0 + $1.sizeBytes } }

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: mode == .trash ? "trash" : "exclamationmark.triangle.fill")
                .font(.system(size: 40))
                .foregroundStyle(mode == .trash ? Color.secondary : Color.red)

            VStack(spacing: 4) {
                Text(items.count == 1 ? "Delete “\(items[0].name)”?" : "Delete \(items.count) models?")
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.center)
                Text(DiskSize.format(total))
                    .font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit()
            }

            // Always show exactly what will be removed, with full paths.
            List(items) { item in
                HStack {
                    Image(systemName: SourceStyle.symbol(for: item.sourceID))
                        .foregroundStyle(SourceStyle.tint(for: item.sourceID))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.name).lineLimit(1).truncationMode(.middle)
                        Text(item.primaryPath.path(percentEncoded: false))
                            .font(.caption).foregroundStyle(.secondary)
                            .lineLimit(1).truncationMode(.head)
                            .help(item.primaryPath.path(percentEncoded: false))
                    }
                    Spacer()
                    Text(DiskSize.format(item.sizeBytes)).monospacedDigit().foregroundStyle(.secondary)
                }
            }
            .frame(height: min(CGFloat(items.count) * 40 + 12, 240))
            .clipShape(RoundedRectangle(cornerRadius: 8))

            Group {
                if mode == .trash {
                    Text("Moves to the Trash — you can undo with ⌘Z or Put Back from Finder. Empty the Trash to reclaim the space.")
                        .foregroundStyle(.secondary)
                } else {
                    Text("Permanently deletes the files. This can’t be undone.")
                        .foregroundStyle(.red)
                }
            }
            .font(.callout)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)

            HStack {
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button(mode == .trash ? "Move to Trash" : "Delete Permanently", role: .destructive) {
                    dismiss()
                    onConfirm()
                }
                .keyboardShortcut(.defaultAction)
                .tint(.red)
            }
            .controlSize(.large)
        }
        .padding(24)
        .frame(width: 480)
    }
}
