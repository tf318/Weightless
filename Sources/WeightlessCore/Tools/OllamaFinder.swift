import Foundation

extension Tool {
    public static let ollama = Tool(id: "ollama", name: "Ollama", symbolName: "shippingbox", accent: .brown)
}

/// Ollama's store. Each model is a manifest at `manifests/<registry>/<namespace>/<model>/<tag>`,
/// a JSON file listing layers kept in `blobs/sha256-<hex>`. Models can share layers.
public struct OllamaFinder: ModelFinder {
    public let tool = Tool.ollama
    public let roots: [URL]
    private var store: URL? { roots.first }

    public init(root: URL) { roots = existingFolders([root]) }

    /// Every store Ollama may have used: `$OLLAMA_MODELS`, `~/.ollama/models`, and the model
    /// location chosen in the app's settings. Changing that setting doesn't move existing
    /// models, so the old store can still hold some.
    static func stores(in env: ToolEnvironment) -> [OllamaFinder] {
        let chosen = SettingsFiles.sqlite(env.path("Library/Application Support/Ollama/db.sqlite"),
                                          query: "SELECT models FROM settings LIMIT 1")
        let candidates = [env.folder(fromVariable: "OLLAMA_MODELS"), env.path(".ollama/models"), SettingsFiles.url(chosen)]
        return existingFolders(candidates.compactMap { $0 }).map { OllamaFinder(root: $0) }
    }

    /// One item per manifest. Its size counts only layers no other model uses, so it is what
    /// deleting it frees. Shared layers are mentioned in the note.
    public func scan() -> [ModelItem] {
        guard let store else { return [] }
        let all = manifests(in: store)
        let users = all.flatMap { Set($0.digests) }.reduce(into: [String: Int]()) { $0[$1, default: 0] += 1 }
        return all.map { manifest in
            let digests = Set(manifest.digests)
            let unique = digests.filter { users[$0] == 1 }.map { Self.blob(store, $0) }
            let shared = digests.filter { (users[$0] ?? 0) > 1 }.map { Self.blob(store, $0) }
            var seen = Set<UInt64>()
            let own = DiskMeasurement.of([manifest.url] + unique, seen: &seen)
            let sharedBytes = DiskMeasurement.of(shared, seen: &seen).bytes
            return ModelItem(
                name: manifest.modelName, tool: tool, format: format(of: manifest, in: store),
                sizeBytes: own.bytes, modified: own.modified, lastUsed: own.lastUsed,
                primaryPath: manifest.url, webPage: manifest.webPage,
                note: ModelItem.sharedNote(bytes: sharedBytes))
        }
    }

    /// Each model's manifest, plus the layers nothing else will still use. A layer shared only
    /// among the models being deleted goes with the first one. Worked out from the store as it
    /// is now, so it stays right even if models changed since the scan.
    public func filesToDelete(for items: [ModelItem]) -> [ModelItem.ID: [URL]] {
        guard let store else { return [:] }
        let all = manifests(in: store)
        let doomed = Set(items.map(\.primaryPath))
        let stillUsed = Set(all.filter { !doomed.contains($0.url) }.flatMap(\.digests))
        let digests = Dictionary(all.map { ($0.url, $0.digests) }, uniquingKeysWith: { a, _ in a })
        var assigned = Set<String>()
        return Dictionary(items.map { item in
            let manifest = item.primaryPath
            let layers = (digests[manifest] ?? [])
                .filter { !stillUsed.contains($0) && assigned.insert($0).inserted }
                .map { Self.blob(store, $0) }
            return (item.id, ([manifest] + layers).filter { FileManager.default.fileExists(atPath: $0.path) })
        }, uniquingKeysWith: { a, _ in a })
    }

    // MARK: Reading the store

    private struct Manifest {
        let url: URL
        let modelName: String
        let digests: [String]
        let webPage: WebPage?
        /// The layer holding the weights themselves, when the manifest marks it.
        let modelDigest: String?
    }

    private struct ManifestJSON: Decodable {
        struct Layer: Decodable {
            let digest: String
            let mediaType: String?
        }
        let config: Layer?
        let layers: [Layer]
    }

    private func manifests(in store: URL) -> [Manifest] {
        let base = store.appendingPathComponent("manifests")
        let e = FileManager.default.enumerator(at: base, includingPropertiesForKeys: [.isRegularFileKey],
                                               options: [.skipsHiddenFiles], errorHandler: { _, _ in true })
        return (e?.allObjects as? [URL] ?? []).compactMap { url in
            let parts = Array(url.canonical.pathComponents.dropFirst(base.canonical.pathComponents.count))
            guard parts.count == 4,
                  let data = try? Data(contentsOf: url),
                  let json = try? JSONDecoder().decode(ManifestJSON.self, from: data) else { return nil }
            let digests = ([json.config].compactMap { $0 } + json.layers).map(\.digest)
            guard digests.allSatisfy(Self.isValidDigest) else { return nil }   // never trust paths from JSON
            let model = json.layers.first { $0.mediaType == "application/vnd.ollama.image.model" }
            return Manifest(url: url.canonical, modelName: Self.displayName(parts), digests: digests,
                            webPage: Self.webPage(parts), modelDigest: model?.digest)
        }
    }

    /// Only `sha256:<64 hex>` digests are accepted, so a manifest can't point outside `blobs/`.
    static func isValidDigest(_ digest: String) -> Bool {
        digest.wholeMatch(of: /sha256:[0-9a-f]{64}/) != nil
    }

    private static func blob(_ store: URL, _ digest: String) -> URL {
        store.appendingPathComponent("blobs")
            .appendingPathComponent(digest.replacingOccurrences(of: ":", with: "-")).canonical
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
            URL(string: "https://ollama.com/\(c[1])/\(c[2])").map { WebPage(site: .ollama, url: $0) }
        case "hf.co", "huggingface.co":
            HuggingFaceFinder.webPage(forRepo: "\(c[1])/\(c[2])")
        default:
            nil
        }
    }

    /// The weights' real format, read from the start of the model file.
    private func format(of manifest: Manifest, in store: URL) -> ModelFormat {
        manifest.modelDigest.flatMap { ModelFileKind.format(ofFileHeader: Self.blob(store, $0)) } ?? .other
    }
}
