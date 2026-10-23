import Foundation

extension URL {
    /// Standardized file URL without a trailing slash, so equal paths compare equal.
    var canonical: URL {
        URL(filePath: standardizedFileURL.path(percentEncoded: false), directoryHint: .notDirectory)
    }

    /// For scan roots only: follow symlinks so a linked models folder (e.g. on an external drive)
    /// is scanned, and so roots compare by their real location. Links *below* a root are never followed.
    var resolvedRoot: URL { resolvingSymlinksInPath().canonical }

    /// True if `self` is `other` or lies inside it.
    func isWithin(_ other: URL) -> Bool {
        let a = canonical.pathComponents, b = other.canonical.pathComponents
        return a.count >= b.count && Array(a.prefix(b.count)) == b
    }
}
