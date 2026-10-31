import Foundation

/// Finds one tool's models on disk and turns its files into `ModelItem`s.
public protocol ModelSource: Sendable {
    var tool: Tool { get }
    /// Existing directories this source scans.
    var roots: [URL] { get }
    func scan(minSize: Int64) -> [ModelItem]

    /// The files to remove for each of these models, all found by this finder.
    /// It gets every model being deleted at once, because some tools share files between models.
    /// The deleter removes nothing outside this finder's `roots`, whatever this returns.
    func filesToDelete(for items: [ModelItem]) -> [ModelItem.ID: [URL]]
}
