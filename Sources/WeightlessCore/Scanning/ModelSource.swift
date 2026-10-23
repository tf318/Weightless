import Foundation

/// Finds one tool's models on disk and turns its files into `ModelItem`s.
public protocol ModelSource: Sendable {
    var tool: Tool { get }
    /// Existing directories this source scans.
    var roots: [URL] { get }
    func scan(minSize: Int64) -> [ModelItem]
}
