import Foundation

/// Finds one tool's models on disk, and decides which files go when they are deleted.
/// Every tool's finder implements both duties, so shared code never needs to know which tool it is.
public protocol ModelFinder: Sendable {
    var tool: Tool { get }
    /// The folders this finder scans. Only folders that exist on this Mac.
    var roots: [URL] { get }
    /// Every model in `roots`, whatever its size. The scanner applies the size limit
    /// after removing duplicates, so a small model can never hide an overlapping one.
    func scan() -> [ModelItem]
    /// The files to remove for each of these models, all found by this finder.
    /// It gets every model being deleted at once, because some tools share files between models.
    /// The deleter removes nothing outside this finder's `roots`, whatever this returns.
    func filesToDelete(for items: [ModelItem]) -> [ModelItem.ID: [URL]]
}
