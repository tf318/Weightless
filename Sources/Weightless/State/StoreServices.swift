import Foundation
import WeightlessCore

struct ScannedLocation: Hashable, Sendable {
    let name: String
    let url: URL
}

/// The store's connection to the outside world (disk), injected so the store can be tested.
struct StoreServices: Sendable {
    var scan: @Sendable (_ customFolders: [URL], _ minSize: Int64) async -> ([ModelItem], [ScannedLocation])
    var delete: @Sendable (_ items: [ModelItem], _ mode: DeleteMode, _ customFolders: [URL]) async -> [DeleteResult]
    var restore: @Sendable (_ results: [DeleteResult]) async -> [String]
    var volume: @Sendable () -> VolumeInfo

    static let live = StoreServices(
        scan: { folders, minSize in
            let sources = ToolCatalog.allSources(userFolders: folders)
            let locations = sources.flatMap { s in s.roots.map { ScannedLocation(name: s.tool.name, url: $0) } }
            return (await Scanner.scan(sources: sources, minSize: minSize), locations)
        },
        // The finders are looked up again at delete time, so each one vouches for its models now.
        delete: { items, mode, folders in
            Deleter.delete(items, using: ToolCatalog.allSources(userFolders: folders), mode: mode)
        },
        restore: { results in Deleter.restore(results) },
        volume: { VolumeInfo.current() })
}
