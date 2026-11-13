import Foundation

/// Size and dates for files or folders.
struct DiskMeasurement: Sendable {
    let bytes: Int64
    let modified: Date?
    let lastUsed: Date?

    /// Measures `urls`, counting each file once across calls that share `seen`.
    static func of(_ urls: [URL], seen: inout Set<UInt64>) -> DiskMeasurement {
        var bytes: Int64 = 0
        var modified: Date?, lastUsed: Date?
        for url in urls {
            bytes += DiskSize.allocatedSize(of: url, seen: &seen)
            for file in files(in: url) {
                let v = try? file.resourceValues(forKeys: [.contentModificationDateKey, .contentAccessDateKey])
                modified = latest(modified, v?.contentModificationDate)
                lastUsed = latest(lastUsed, v?.contentAccessDate)
            }
        }
        return DiskMeasurement(bytes: bytes, modified: modified, lastUsed: lastUsed)
    }

    static func of(_ url: URL) -> DiskMeasurement {
        var seen = Set<UInt64>()
        return of([url], seen: &seen)
    }

    private static func files(in url: URL) -> [URL] {
        let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
        guard isDir else { return [url] }
        let e = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.isRegularFileKey],
                                               options: [], errorHandler: { _, _ in true })
        return (e?.allObjects as? [URL] ?? []).filter {
            (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
        }
    }

    private static func latest(_ a: Date?, _ b: Date?) -> Date? {
        switch (a, b) {
        case let (a?, b?): max(a, b)
        default: a ?? b
        }
    }
}
