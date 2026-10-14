import SwiftUI
import ModelCleanupCore

/// System Settings–style capacity bar: other data, models (with selection highlighted), and free space.
struct StorageBarView: View {
    let modelBytes: Int64
    let selectedBytes: Int64
    @State private var volume = VolumeInfo.current()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Macintosh HD").font(.headline)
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
                    Rectangle().fill(.quaternary)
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
                legend(Color.primary.opacity(0.12), "Free")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
        .onChange(of: modelBytes) { volume = VolumeInfo.current() }
        .accessibilityElement(children: .combine)
    }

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

struct VolumeInfo {
    let total: Int64
    let free: Int64

    static func current() -> VolumeInfo {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let v = try? home.resourceValues(forKeys: [.volumeTotalCapacityKey,
                                                   .volumeAvailableCapacityForImportantUsageKey])
        return VolumeInfo(total: Int64(v?.volumeTotalCapacity ?? 0),
                          free: v?.volumeAvailableCapacityForImportantUsage ?? 0)
    }
}
