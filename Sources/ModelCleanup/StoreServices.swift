import Foundation
import ModelCleanupCore

struct ScannedLocation: Hashable, Sendable {
    let name: String
    let url: URL
}

/// The store's connection to the outside world (disk), injected so the store can be tested.
struct StoreServices: Sendable {
    var scan: @Sendable (_ customFolders: [URL], _ minSize: Int64) async -> ([ModelItem], [ScannedLocation])
    var delete: @Sendable (_ items: [ModelItem], _ mode: DeleteMode) async -> [DeleteResult]
    var restore: @Sendable (_ results: [DeleteResult]) async -> [String]

    static let live = StoreServices(
        scan: { folders, minSize in
            let builtIn = SourceRegistry.builtInSources()
            let custom = SourceRegistry.customSource(folders: folders, excluding: builtIn.flatMap(\.roots))
            let sources = builtIn + [custom]
            let locations = sources.flatMap { s in s.roots.map { ScannedLocation(name: s.displayName, url: $0) } }
            return (await Scanner.scan(sources: sources, minSize: minSize), locations)
        },
        delete: { items, mode in Deleter.delete(items, mode: mode) },
        restore: { results in Deleter.restore(results) })
}
