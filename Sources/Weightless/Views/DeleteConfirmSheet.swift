import SwiftUI
import WeightlessCore

struct DeleteConfirmSheet: View {
    let items: [ModelItem]
    let mode: DeleteMode
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: mode.symbol)
                .font(.system(size: 40))
                .foregroundStyle(mode == .trash ? Color.secondary : Color.red)

            VStack(spacing: 4) {
                Text(items.count == 1 ? "Delete “\(items[0].name)”?" : "Delete \(items.count) models?")
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.center)
                Text(DiskSize.format(items.totalBytes))
                    .font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit()
            }

            // Always show exactly what will be removed, with full paths.
            List(items) { item in
                HStack {
                    ToolIcon(tool: item.tool)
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

            Text(mode.explanation)
                .foregroundStyle(mode == .trash ? Color.secondary : Color.red)
                .font(.callout)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)

            HStack {
                Button("Cancel", role: .cancel, action: onCancel)
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button(mode.confirmTitle, role: .destructive, action: onConfirm)
                .keyboardShortcut(.defaultAction)
                .tint(.red)
            }
            .controlSize(.large)
        }
        .padding(24)
        .frame(width: 480)
    }
}
