import Foundation

/// Ollama's content-addressed store: `manifests/<registry>/<namespace>/<model>/<tag>` (JSON)
/// referencing layers in `blobs/sha256-<hex>`. Blobs can be shared between models.
public struct OllamaSource: ModelSource {
    public let id = "ollama"
    public let displayName = "Ollama"
    public let roots: [URL]
    var root: URL { roots[0] }

    public init(root: URL) { roots = [root.canonical] }

    public struct Manifest: Sendable {
        public let url: URL
        public let modelName: String
        public let digests: [String]
    }

    private struct ManifestJSON: Decodable {
        struct Layer: Decodable { let digest: String }
        let config: Layer?
        let layers: [Layer]
    }

    public static func blobPath(root: URL, digest: String) -> URL {
        root.appendingPathComponent("blobs")
            .appendingPathComponent(digest.replacingOccurrences(of: ":", with: "-")).canonical
    }

    public func manifests() -> [Manifest] {
        let base = root.appendingPathComponent("manifests")
        let e = FileManager.default.enumerator(at: base, includingPropertiesForKeys: [.isRegularFileKey],
                                               options: [.skipsHiddenFiles], errorHandler: { _, _ in true })
        return (e?.allObjects as? [URL] ?? []).compactMap { url in
            let rel = Array(url.canonical.pathComponents.dropFirst(base.canonical.pathComponents.count))
            guard rel.count == 4,
                  let data = try? Data(contentsOf: url),
                  let json = try? JSONDecoder().decode(ManifestJSON.self, from: data) else { return nil }
            return Manifest(url: url.canonical, modelName: Self.displayName(rel),
                            digests: ([json.config].compactMap { $0 } + json.layers).map(\.digest))
        }
    }

    /// `[registry, namespace, model, tag]` → the name `ollama list` shows.
    static func displayName(_ c: [String]) -> String {
        var name = "\(c[2]):\(c[3])"
        if c[1] != "library" { name = "\(c[1])/\(name)" }
        if c[0] != "registry.ollama.ai" { name = "\(c[0])/\(name)" }
        return name
    }

    /// Blobs that become unreferenced once `deleting` manifests are gone. Computed from
    /// current disk state, so it stays correct even if models changed since the scan.
    public func blobsToRemove(deleting: Set<URL>) -> [URL] {
        let all = manifests()
        let kept = Set(all.filter { !deleting.contains($0.url) }.flatMap(\.digests))
        let doomed = Set(all.filter { deleting.contains($0.url) }.flatMap(\.digests))
        return doomed.subtracting(kept).sorted()
            .map { Self.blobPath(root: root, digest: $0) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    public func scan(minSize: Int64) -> [ModelItem] {
        let all = manifests()
        let useCount = all.flatMap(\.digests).reduce(into: [String: Int]()) { $0[$1, default: 0] += 1 }
        return all.compactMap { manifest in
            let unique = manifest.digests.filter { useCount[$0] == 1 }.map { Self.blobPath(root: root, digest: $0) }
            let shared = manifest.digests.filter { (useCount[$0] ?? 0) > 1 }.map { Self.blobPath(root: root, digest: $0) }
            var seen = Set<UInt64>()
            let own = DiskMeasurement.of([manifest.url] + unique, seen: &seen)
            let sharedBytes = DiskMeasurement.of(shared, seen: &seen).bytes
            guard own.bytes + sharedBytes >= minSize else { return nil }
            return ModelItem(
                name: manifest.modelName, sourceID: id, sourceName: displayName, format: .ollama,
                sizeBytes: own.bytes, modified: own.modified, lastUsed: own.lastUsed,
                primaryPath: manifest.url,
                deletion: .ollamaManifest(root: root, manifest: manifest.url, modelName: manifest.modelName),
                note: sharedBytes > 0 ? "\(DiskSize.format(sharedBytes)) shared with other models" : nil)
        }
    }
}
