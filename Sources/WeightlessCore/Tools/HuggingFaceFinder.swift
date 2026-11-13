import Foundation

extension Tool {
    public static let huggingFace = Tool(id: "huggingface", name: "Hugging Face",
                                         symbolName: "face.smiling", accent: .orange)
}

/// The shared Hugging Face cache, where MLX, vLLM, transformers and newer llama.cpp keep models.
/// Each model is a `models--org--name` folder holding `blobs/` and `snapshots/` (links into blobs).
public struct HuggingFaceFinder: ModelFinder {
    public let tool = Tool.huggingFace
    public let roots: [URL]

    public init(root: URL) { roots = existingFolders([root]) }

    /// `$HF_HUB_CACHE`, else `$HF_HOME/hub`, else `~/.cache/huggingface/hub`.
    public static func standard(in env: ToolEnvironment) -> HuggingFaceFinder {
        HuggingFaceFinder(root: env.folder(fromVariable: "HF_HUB_CACHE")
            ?? env.folder(fromVariable: "HF_HOME")?.appending(path: "hub")
            ?? env.path(".cache/huggingface/hub"))
    }

    public func scan() -> [ModelItem] {
        roots.flatMap { root in
            let repos = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
            return repos.compactMap { makeItem(repo: $0.canonical) }
        }
    }

    /// A repository's folder, plus its lock folder if one is left over.
    public func filesToDelete(for items: [ModelItem]) -> [ModelItem.ID: [URL]] {
        Dictionary(items.map { item in
            let repo = item.primaryPath
            let lock = repo.deletingLastPathComponent().appendingPathComponent(".locks")
                .appendingPathComponent(repo.lastPathComponent).canonical
            return (item.id, FileManager.default.fileExists(atPath: lock.path) ? [repo, lock] : [repo])
        }, uniquingKeysWith: { a, _ in a })
    }

    /// A repository's page, such as `huggingface.co/mlx-community/Qwen3-8B-4bit`.
    static func webPage(forRepo repo: String) -> WebPage? {
        URL(string: "https://huggingface.co/\(repo)").map { WebPage(site: .huggingFace, url: $0) }
    }

    private func makeItem(repo: URL) -> ModelItem? {
        let dirName = repo.lastPathComponent
        guard dirName.hasPrefix("models--") else { return nil }   // skips datasets and spaces
        let m = DiskMeasurement.of(repo)   // snapshot links aren't followed, so blobs count once
        let name = dirName.components(separatedBy: "--").dropFirst().joined(separator: "/")
        return ModelItem(
            name: name, tool: tool,
            format: ModelFileKind.format(fileNames: snapshotFileNames(repo), modelName: name),
            sizeBytes: m.bytes, modified: m.modified, lastUsed: m.lastUsed,
            primaryPath: repo, webPage: Self.webPage(forRepo: name))
    }

    private func snapshotFileNames(_ repo: URL) -> [String] {
        let e = FileManager.default.enumerator(atPath: repo.appendingPathComponent("snapshots").path)
        return (e?.allObjects as? [String] ?? []).map { ($0 as NSString).lastPathComponent }
    }
}
