import Foundation

/// Size and dates for a file or directory, gathered in one walk.
public struct DiskMeasurement: Sendable {
    public var bytes: Int64 = 0
    public var modified: Date?
    public var lastUsed: Date?

    public static func of(_ urls: [URL], seen: inout Set<UInt64>) -> DiskMeasurement {
        var m = DiskMeasurement()
        for url in urls { m.add(url, seen: &seen) }
        return m
    }

    public static func of(_ url: URL) -> DiskMeasurement {
        var seen = Set<UInt64>()
        return of([url], seen: &seen)
    }

    private mutating func add(_ url: URL, seen: inout Set<UInt64>) {
        bytes += DiskSize.allocatedSize(of: url, seen: &seen)
        for file in Self.files(in: url) {
            let v = try? file.resourceValues(forKeys: [.contentModificationDateKey, .contentAccessDateKey])
            modified = Self.latest(modified, v?.contentModificationDate)
            lastUsed = Self.latest(lastUsed, v?.contentAccessDate)
        }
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
