import Foundation

/// Ollama's content-addressed store: `manifests/<registry>/<namespace>/<model>/<tag>` (JSON)
/// referencing layers in `blobs/sha256-<hex>`. Blobs can be shared between models.
public struct OllamaSource: ModelSource {
    public let tool = Tool.ollama
    public let roots: [URL]
    var root: URL { roots[0] }

    public init(root: URL) { roots = [root.resolvedRoot] }

    /// `$OLLAMA_MODELS`, else `~/.ollama/models`.
    public static func defaultRoot(in env: ToolEnvironment) -> URL {
        env.folder(fromVariable: "OLLAMA_MODELS") ?? env.path(".ollama/models")
    }

    public struct Manifest: Sendable {
        public let url: URL
        public let modelName: String
        public let digests: [String]
        public let webPage: WebPage?
        /// The layer holding the weights themselves, when the manifest marks it.
        public let modelDigest: String?
    }

    private struct ManifestJSON: Decodable {
        struct Layer: Decodable {
            let digest: String
            let mediaType: String?
        }
        let config: Layer?
        let layers: [Layer]
    }

    /// Only `sha256:<64 hex>` digests are accepted, so a manifest can't point outside `blobs/`.
    static func isValidDigest(_ digest: String) -> Bool {
        digest.wholeMatch(of: /sha256:[0-9a-f]{64}/) != nil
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
            let digests = ([json.config].compactMap { $0 } + json.layers).map(\.digest)
            guard digests.allSatisfy(Self.isValidDigest) else { return nil }   // never trust paths from JSON
            let model = json.layers.first { $0.mediaType == "application/vnd.ollama.image.model" }
            return Manifest(url: url.canonical, modelName: Self.displayName(rel), digests: digests,
                            webPage: Self.webPage(rel), modelDigest: model?.digest)
        }
    }

    /// `[registry, namespace, model, tag]` → the name `ollama list` shows.
    static func displayName(_ c: [String]) -> String {
        var name = "\(c[2]):\(c[3])"
        if c[1] != "library" { name = "\(c[1])/\(name)" }
        if c[0] != "registry.ollama.ai" { name = "\(c[0])/\(name)" }
        return name
    }

    /// `[registry, namespace, model, tag]` → the model's page. Ollama's own models live on
    /// ollama.com. Models pulled with `ollama pull hf.co/…` come from Hugging Face.
    static func webPage(_ c: [String]) -> WebPage? {
        switch c[0] {
        case "registry.ollama.ai":
            return URL(string: "https://ollama.com/\(c[1])/\(c[2])").map { WebPage(site: .ollama, url: $0) }
        case "hf.co", "huggingface.co":
            return HuggingFaceHubSource.webPage(forRepo: "\(c[1])/\(c[2])")
        default:
            return nil
        }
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

    /// For each manifest being deleted, in order, the blobs nothing else will still use.
    /// A blob shared only among the manifests being deleted goes with the first one that uses it.
    public func blobsToRemove(byManifest doomed: [URL]) -> [URL: [URL]] {
        let digestsByManifest = Dictionary(manifests().map { ($0.url, $0.digests) }, uniquingKeysWith: { a, _ in a })
        var remaining = Set(blobsToRemove(deleting: Set(doomed)))
        var plan: [URL: [URL]] = [:]
        for manifest in doomed {
            plan[manifest] = (digestsByManifest[manifest] ?? [])
                .map { Self.blobPath(root: root, digest: $0) }
                .filter { remaining.remove($0) != nil }
        }
        return plan
    }

    /// Each model's manifest, plus the files only it uses. A file shared only among the models
    /// being deleted goes with the first one, and a file another model still needs stays.
    public func filesToDelete(for items: [ModelItem]) -> [ModelItem.ID: [URL]] {
        let manifests = items.map(\.primaryPath)
        let blobs = blobsToRemove(byManifest: manifests)
        return Dictionary(items.map { item in
            let manifest = item.primaryPath
            let own = FileManager.default.fileExists(atPath: manifest.path) ? [manifest] : []
            return (item.id, own + (blobs[manifest] ?? []))
        }, uniquingKeysWith: { a, _ in a })
    }

    /// The weights' real format, read from the start of the model file.
    private func format(of manifest: Manifest) -> ModelFormat {
        manifest.modelDigest
            .flatMap { ModelFileKind.format(ofFileHeader: Self.blobPath(root: root, digest: $0)) } ?? .other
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
                name: manifest.modelName, tool: tool, format: format(of: manifest),
                sizeBytes: own.bytes, modified: own.modified, lastUsed: own.lastUsed,
                primaryPath: manifest.url,
                webPage: manifest.webPage,
                note: sharedBytes > 0 ? "\(DiskSize.format(sharedBytes)) shared with other models" : nil)
        }
    }
}

extension Tool {
    public static let ollama = Tool(id: "ollama", name: "Ollama", symbolName: "shippingbox", accent: .brown)
}
