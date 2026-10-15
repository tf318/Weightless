import Foundation

/// A place a tool keeps models, and how to turn its files into `ModelItem`s.
/// Add support for a new tool by adding a conforming type or a `GenericFileSource` entry.
public protocol ModelSource: Sendable {
    var id: String { get }
    var displayName: String { get }
    /// Existing directories this source scans.
    var roots: [URL] { get }
    func scan(minSize: Int64) -> [ModelItem]
}
