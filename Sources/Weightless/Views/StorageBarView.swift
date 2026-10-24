import SwiftUI
import WeightlessCore

/// System Settings–style capacity bar: other data, models (with selection highlighted), and free space.
struct StorageBarView: View {
    let volume: VolumeInfo
    let modelBytes: Int64
    let selectedBytes: Int64

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(volume.name).font(.headline)
                Spacer()
                Text("\(DiskSize.format(volume.free)) available of \(DiskSize.format(volume.total))")
                    .font(.callout).foregroundStyle(.secondary).monospacedDigit()
            }
            GeometryReader { geo in
                let w = geo.size.width
                let total = max(Double(volume.total), 1)
                let models = Double(modelBytes) / total * w
                let selected = Double(selectedBytes) / total * w
                let other = max(Double(volume.total - volume.free - modelBytes), 0) / total * w
                HStack(spacing: 1.5) {
                    segment(Color.secondary.opacity(0.45), width: other)
                    segment(Color.accentColor, width: max(models - selected, 0))
                    if selected > 0 { segment(Color.red, width: max(selected, 3)) }
                    Rectangle().fill(Self.freeColor)
                }
                .clipShape(Capsule())
            }
            .frame(height: 14)
            .animation(.smooth, value: selectedBytes)
            .animation(.smooth, value: modelBytes)

            HStack(spacing: 16) {
                legend(Color.secondary.opacity(0.45), "Other")
                legend(Color.accentColor, "Models \(DiskSize.format(modelBytes))")
                if selectedBytes > 0 { legend(Color.red, "Selected \(DiskSize.format(selectedBytes))") }
                legend(Self.freeColor, "Free \(DiskSize.format(volume.free))")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
    }

    /// Free space: light enough to read as empty, strong enough to see in dark mode.
    private static let freeColor = Color.primary.opacity(0.18)

    private func segment(_ style: some ShapeStyle, width: Double) -> some View {
        Rectangle().fill(style).frame(width: max(width, 0))
    }

    private func legend(_ color: some ShapeStyle, _ text: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(text).monospacedDigit()
        }
    }
}
