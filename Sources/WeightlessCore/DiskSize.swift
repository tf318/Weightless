import Foundation

/// Measures space actually used on disk, counting each inode once and never following symlinks.
public enum DiskSize {
    static let keys: [URLResourceKey] = [
        .isSymbolicLinkKey, .isRegularFileKey, .totalFileAllocatedSizeKey, .fileAllocatedSizeKey,
    ]

    public static func allocatedSize(of url: URL) -> Int64 {
        var seen = Set<UInt64>()
        return allocatedSize(of: url, seen: &seen)
    }

    public static func allocatedSize(of url: URL, seen: inout Set<UInt64>) -> Int64 {
        guard let values = try? url.resourceValues(forKeys: Set(keys)) else { return 0 }
        if values.isSymbolicLink == true { return 0 }
        if values.isRegularFile == true { return fileSize(url, values, &seen) }

        var total: Int64 = 0
        let enumerator = FileManager.default.enumerator(
            at: url, includingPropertiesForKeys: keys, options: [], errorHandler: { _, _ in true })
        while let child = enumerator?.nextObject() as? URL {
            guard let v = try? child.resourceValues(forKeys: Set(keys)),
                  v.isSymbolicLink != true, v.isRegularFile == true else { continue }
            total += fileSize(child, v, &seen)
        }
        return total
    }

    private static func fileSize(_ url: URL, _ values: URLResourceValues, _ seen: inout Set<UInt64>) -> Int64 {
        var st = stat()
        if lstat(url.path, &st) == 0 {
            guard seen.insert(UInt64(st.st_ino)).inserted else { return 0 }
        }
        return Int64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? 0)
    }

    public static func format(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
