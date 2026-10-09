import Foundation

extension URL {
    /// Standardized file URL without a trailing slash, so equal paths compare equal.
    var canonical: URL {
        URL(filePath: standardizedFileURL.path(percentEncoded: false), directoryHint: .notDirectory)
    }

    /// True if `self` is `other` or lies inside it.
    func isWithin(_ other: URL) -> Bool {
        let a = canonical.pathComponents, b = other.canonical.pathComponents
        return a.count >= b.count && Array(a.prefix(b.count)) == b
    }
}
