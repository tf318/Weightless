import Foundation

/// Runs all sources concurrently and merges their results into one de-duplicated list.
public enum Scanner {
    /// The size threshold is applied after de-duplication, so a small item can never hide
    /// (or be hidden by) an overlapping one.
    public static func scan(sources: [any ModelSource], minSize: Int64) async -> [ModelItem] {
        let all = await withTaskGroup(of: [ModelItem].self) { group in
            for source in sources {
                group.addTask { source.scan(minSize: 0) }
            }
            return await group.reduce(into: []) { $0 += $1 }
        }
        return deduplicated(all)
            .filter { $0.sizeBytes >= minSize }
            .sorted { $0.sizeBytes > $1.sizeBytes }
    }

    /// When two items overlap on disk, keep the one from a dedicated source over "custom",
    /// otherwise the more specific (deeper) path.
    static func deduplicated(_ items: [ModelItem]) -> [ModelItem] {
        let ranked = items.sorted { a, b in
            let (ac, bc) = (a.sourceID == "custom", b.sourceID == "custom")
            if ac != bc { return !ac }
            return a.primaryPath.pathComponents.count > b.primaryPath.pathComponents.count
        }
        var kept: [ModelItem] = []
        for item in ranked where !kept.contains(where: { overlaps($0.primaryPath, item.primaryPath) }) {
            kept.append(item)
        }
        return kept
    }

    private static func overlaps(_ a: URL, _ b: URL) -> Bool { a.isWithin(b) || b.isWithin(a) }
}
