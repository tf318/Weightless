import Foundation

/// The shared Hugging Face hub cache (`models--org--name/{blobs,snapshots}`),
/// used by MLX, vLLM, transformers and newer llama.cpp.
public struct HuggingFaceHubSource: ModelSource {
    public let tool = Tool.huggingFace
    public let roots: [URL]

    public init(root: URL) { roots = [root.resolvedRoot] }

    /// `$HF_HUB_CACHE`, else `$HF_HOME/hub`, else `~/.cache/huggingface/hub`.
    public static func defaultRoot(in env: ToolEnvironment) -> URL {
        env.folder(fromVariable: "HF_HUB_CACHE")
            ?? env.folder(fromVariable: "HF_HOME")?.appending(path: "hub")
            ?? env.path(".cache/huggingface/hub")
    }

    public func scan(minSize: Int64) -> [ModelItem] {
        roots.flatMap { root in
            let repos = (try? FileManager.default.contentsOfDirectory(
                at: root, includingPropertiesForKeys: nil)) ?? []
            return repos.compactMap { makeItem(repo: $0.canonical, root: root, minSize: minSize) }
        }
    }

    private func makeItem(repo: URL, root: URL, minSize: Int64) -> ModelItem? {
        let dirName = repo.lastPathComponent
        guard dirName.hasPrefix("models--") else { return nil }
        let m = DiskMeasurement.of(repo)   // snapshot symlinks aren't followed, so blobs count once
        guard m.bytes >= minSize else { return nil }

        let name = dirName.components(separatedBy: "--").dropFirst().joined(separator: "/")
        return ModelItem(
            name: name, tool: tool,
            format: ModelFileKind.format(fileNames: snapshotFileNames(repo), modelName: name),
            sizeBytes: m.bytes, modified: m.modified, lastUsed: m.lastUsed,
            primaryPath: repo, webPage: Self.webPage(forRepo: name))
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
    public static func webPage(forRepo repo: String) -> WebPage? {
        URL(string: "https://huggingface.co/\(repo)").map { WebPage(site: .huggingFace, url: $0) }
    }

    private func snapshotFileNames(_ repo: URL) -> [String] {
        let snaps = repo.appendingPathComponent("snapshots")
        let e = FileManager.default.enumerator(atPath: snaps.path)
        return (e?.allObjects as? [String] ?? []).map { ($0 as NSString).lastPathComponent }
    }
}

extension Tool {
    public static let huggingFace = Tool(id: "huggingface", name: "Hugging Face",
                                         symbolName: "face.smiling", accent: .orange)
}
