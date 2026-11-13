import Foundation

/// The folders in `urls` that exist, with links resolved. Duplicates and folders inside another
/// listed folder are dropped, since the outer folder already covers them.
func existingFolders(_ urls: [URL]) -> [URL] {
    let dirs = urls.map(\.resolvedRoot).filter { url in
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue
    }
    var result: [URL] = []
    for url in dirs where !result.contains(where: { url.isWithin($0) }) {
        result.removeAll { $0.isWithin(url) }
        result.append(url)
    }
    return result
}
