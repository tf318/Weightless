import Foundation

public enum DeleteMode: String, Sendable, CaseIterable {
    case trash, permanent
}

/// A file moved to the Trash, remembered so it can be put back.
public struct TrashedFile: Hashable, Sendable {
    public let original: URL
    public let trashed: URL
}

public struct DeleteResult: Sendable {
    public let item: ModelItem
    public let error: String?
    public let trashed: [TrashedFile]

    public init(item: ModelItem, error: String?, trashed: [TrashedFile]) {
        self.item = item
        self.error = error
        self.trashed = trashed
    }
}

/// Carries out each item's `Deletion`. Never touches anything an item didn't declare,
/// except Ollama blobs that become unreferenced — recomputed from disk at delete time.
public enum Deleter {
    /// Moves a file to the Trash and returns where it went.
    public typealias Trasher = @Sendable (URL) throws -> URL

    public static let systemTrash: Trasher = { url in
        var result: NSURL?
        try FileManager.default.trashItem(at: url, resultingItemURL: &result)
        return (result as URL?) ?? url
    }

    public static func delete(_ items: [ModelItem], mode: DeleteMode,
                              trash: Trasher = systemTrash) -> [DeleteResult] {
        let ollamaBlobs = plannedOllamaBlobs(items)
        return items.map { item in
            switch item.deletion {
            case .paths(let urls):
                return remove(urls, item: item, mode: mode, trash: trash, missingIsError: true)
            case let .ollamaManifest(_, manifest, _):
                // Files are removed directly (not via `ollama rm`): that always acts on exactly the
                // store we scanned, and keeps trashed models restorable.
                guard FileManager.default.fileExists(atPath: manifest.path) else {
                    return DeleteResult(item: item, error: "Already removed", trashed: [])
                }
                return remove([manifest] + (ollamaBlobs[item.id] ?? []), item: item, mode: mode,
                              trash: trash, missingIsError: false)
            }
        }
    }

    /// Puts trashed files back where they came from. Returns error messages (empty on success).
    public static func restore(_ results: [DeleteResult]) -> [String] {
        results.flatMap(\.trashed).compactMap { file in
            do {
                try FileManager.default.createDirectory(
                    at: file.original.deletingLastPathComponent(), withIntermediateDirectories: true)
                try FileManager.default.moveItem(at: file.trashed, to: file.original)
                return nil
            } catch {
                return "\(file.original.lastPathComponent): \(error.localizedDescription)"
            }
        }
    }


    /// For each Ollama item, the blobs that become unreferenced once every Ollama item in this
    /// batch is gone. A blob shared only within the batch is assigned to the first item using it.
    static func plannedOllamaBlobs(_ items: [ModelItem]) -> [String: [URL]] {
        var byRoot: [URL: [(item: ModelItem, manifest: URL)]] = [:]
        for item in items {
            if case let .ollamaManifest(root, manifest, _) = item.deletion {
                byRoot[root, default: []].append((item, manifest))
            }
        }
        var plan: [String: [URL]] = [:]
        for (root, entries) in byRoot {
            let source = OllamaSource(root: root)
            var remaining = Set(source.blobsToRemove(deleting: Set(entries.map(\.manifest))))
            let digestsByManifest = Dictionary(source.manifests().map { ($0.url, $0.digests) },
                                               uniquingKeysWith: { a, _ in a })
            for entry in entries {
                let mine = (digestsByManifest[entry.manifest] ?? [])
                    .map { OllamaSource.blobPath(root: root, digest: $0) }
                    .filter { remaining.remove($0) != nil }
                plan[entry.item.id] = mine
            }
        }
        return plan
    }

    private static func remove(_ urls: [URL], item: ModelItem, mode: DeleteMode,
                               trash: Trasher, missingIsError: Bool) -> DeleteResult {
        var trashed: [TrashedFile] = []
        var errors: [String] = []
        var removedAny = false
        for url in urls where FileManager.default.fileExists(atPath: url.path) {
            do {
                switch mode {
                case .trash: trashed.append(TrashedFile(original: url, trashed: try trash(url)))
                case .permanent: try FileManager.default.removeItem(at: url)
                }
                removedAny = true
            } catch {
                errors.append(error.localizedDescription)
            }
        }
        if !removedAny && errors.isEmpty && missingIsError { errors.append("Already removed") }
        return DeleteResult(item: item, error: errors.isEmpty ? nil : errors.joined(separator: "; "),
                            trashed: trashed)
    }

}
