import Foundation

/// The disk that holds your home folder: its name as Finder shows it, and its space.
struct VolumeInfo: Equatable, Sendable {
    let name: String
    let total: Int64
    let free: Int64

    static let unknown = VolumeInfo(name: "Disk", total: 0, free: 0)

    static func current(for url: URL = FileManager.default.homeDirectoryForCurrentUser) -> VolumeInfo {
        let v = try? url.resourceValues(forKeys: [.volumeLocalizedNameKey, .volumeTotalCapacityKey,
                                                  .volumeAvailableCapacityForImportantUsageKey])
        return VolumeInfo(name: v?.volumeLocalizedName ?? unknown.name,
                          total: Int64(v?.volumeTotalCapacity ?? 0),
                          free: v?.volumeAvailableCapacityForImportantUsage ?? 0)
    }
}
