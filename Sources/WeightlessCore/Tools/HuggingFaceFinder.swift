import Foundation

extension Tool {
    public static let huggingFace = Tool(id: "huggingface", name: "Hugging Face",
                                         symbolName: "face.smiling", accent: .orange)
}

/// The Hugging Face cache layout, where MLX, vLLM, transformers and newer llama.cpp keep models.
/// Each model is a `models--org--name` folder with `blobs/` and `snapshots/` (links into blobs).
/// Newer versions keep the file data in one shared `blobs/` folder at the top of the cache,
/// and each model's own `blobs/` holds only links into it. Other tools reuse this layout,
/// so the finder takes the tool whose models it lists.
public struct HuggingFaceFinder: ModelFinder {
    public let tool: Tool
    public let roots: [URL]

    public init(tool: Tool = .huggingFace, root: URL) {
        self.tool = tool
        roots = existingFolders([root])
    }

    /// `$HF_HUB_CACHE`, the older `$HUGGINGFACE_HUB_CACHE`, `$HF_HOME/hub`,
    /// `$XDG_CACHE_HOME/huggingface/hub`, else `~/.cache/huggingface/hub`.
    public static func standard(in env: ToolEnvironment) -> HuggingFaceFinder {
        HuggingFaceFinder(root: env.folder(fromVariable: "HF_HUB_CACHE")
            ?? env.folder(fromVariable: "HUGGINGFACE_HUB_CACHE")
            ?? env.folder(fromVariable: "HF_HOME")?.appending(path: "hub")
            ?? env.folder(fromVariable: "XDG_CACHE_HOME")?.appending(path: "huggingface/hub")
            ?? env.path(".cache/huggingface/hub"))
    }

    /// One item per model folder. Its size counts its own files plus shared-store files no
    /// other model uses, so it is what deleting it frees.
    public func scan() -> [ModelItem] {
        roots.flatMap { root in
            let repos = repositories(in: root)
            let links = Dictionary(uniqueKeysWithValues: repos.map { ($0, storeFiles(linkedFrom: $0, root: root)) })
            let users = links.values.flatMap { $0 }.reduce(into: [URL: Int]()) { $0[$1, default: 0] += 1 }
            return repos.map { repo in
                let mine = links[repo] ?? []
                var seen = Set<UInt64>()
                let own = DiskMeasurement.of([repo] + mine.filter { users[$0] == 1 }, seen: &seen)
                let shared = DiskMeasurement.of(mine.filter { (users[$0] ?? 0) > 1 }, seen: &seen).bytes
                return makeItem(repo: repo, measurement: own, sharedBytes: shared)
            }
        }
    }

    /// A model's folder, its leftover lock folder, and the shared-store files only it uses.
    /// Worked out from the cache as it is now.
    public func filesToDelete(for items: [ModelItem]) -> [ModelItem.ID: [URL]] {
        var plan: [ModelItem.ID: [URL]] = [:]
        for root in roots {
            let mine = items.filter { $0.primaryPath.deletingLastPathComponent().canonical == root }
            guard !mine.isEmpty else { continue }
            let doomed = Set(mine.map(\.primaryPath))
            let stillUsed = Set(repositories(in: root).filter { !doomed.contains($0) }
                .flatMap { storeFiles(linkedFrom: $0, root: root) })
            var assigned = Set<URL>()
            for item in mine {
                let repo = item.primaryPath
                let lock = root.appending(path: ".locks").appending(path: repo.lastPathComponent).canonical
                let store = storeFiles(linkedFrom: repo, root: root)
                    .filter { !stillUsed.contains($0) && assigned.insert($0).inserted }
                plan[item.id] = ([repo, lock] + store).filter { FileManager.default.fileExists(atPath: $0.path) }
            }
        }
        return plan
    }

    /// Only model folders sitting directly in this cache.
    public func claims(_ item: ModelItem) -> Bool {
        item.tool == tool && item.primaryPath.lastPathComponent.hasPrefix("models--")
            && roots.contains(item.primaryPath.deletingLastPathComponent().canonical)
    }

    /// A repository's page, such as `huggingface.co/mlx-community/Qwen3-8B-4bit`.
    static func webPage(forRepo repo: String) -> WebPage? {
        URL(string: "https://huggingface.co/\(repo)").map { WebPage(site: .huggingFace, url: $0) }
    }

    // MARK: Reading the cache

    /// Model folders in `root`. Datasets, spaces and the shared store are left out.
    private func repositories(in root: URL) -> [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? [])
            .map(\.canonical)
            .filter { $0.lastPathComponent.hasPrefix("models--") }
    }

    /// Files in the shared store that this model's `blobs/` links point to.
    private func storeFiles(linkedFrom repo: URL, root: URL) -> [URL] {
        let store = root.appending(path: "blobs")
        let blobs = repo.appending(path: "blobs")
        let names = (try? FileManager.default.contentsOfDirectory(atPath: blobs.path)) ?? []
        return names.compactMap { name in
            guard let target = try? FileManager.default.destinationOfSymbolicLink(atPath: blobs.appending(path: name).path)
            else { return nil }
            let url = URL(filePath: target, relativeTo: blobs).standardizedFileURL.canonical
            return url.isWithin(store) && FileManager.default.fileExists(atPath: url.path) ? url : nil
        }
    }

    private func makeItem(repo: URL, measurement m: DiskMeasurement, sharedBytes: Int64) -> ModelItem {
        let name = repo.lastPathComponent.components(separatedBy: "--").dropFirst().joined(separator: "/")
        return ModelItem(
            name: name, tool: tool,
            format: ModelFileKind.format(fileNames: snapshotFileNames(repo), modelName: name),
            sizeBytes: m.bytes, modified: m.modified, lastUsed: m.lastUsed,
            primaryPath: repo, webPage: Self.webPage(forRepo: name),
            note: ModelItem.sharedNote(bytes: sharedBytes))
    }

    private func snapshotFileNames(_ repo: URL) -> [String] {
        let e = FileManager.default.enumerator(atPath: repo.appending(path: "snapshots").path)
        return (e?.allObjects as? [String] ?? []).map { ($0 as NSString).lastPathComponent }
    }
}
