import SwiftUI

/// Transient confirmation shown after a deletion, with an optional Undo action.
struct ToastView: View {
    let message: String
    let onUndo: (() -> Void)?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .symbolEffect(.bounce, value: message)
            Text(message).fontWeight(.medium).monospacedDigit()
            if let onUndo {
                Divider().frame(height: 16)
                Button("Undo", action: onUndo)
                    .buttonStyle(.plain)
                    .foregroundStyle(Color.accentColor)
                    .fontWeight(.semibold)
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 10)
        .background(.regularMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.15), radius: 12, y: 4)
        .accessibilityElement(children: .combine)
    }
}
