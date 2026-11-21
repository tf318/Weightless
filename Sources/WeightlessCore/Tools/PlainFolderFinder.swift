import Foundation

/// Finds model files under folders and groups them into models.
/// Serves every tool that keeps plain weight files in folders, plus your own folders.
///
/// Safety rule: a folder is only offered for deletion as one model when it is clearly a model
/// folder — it holds nothing much besides weights and sidecars, contains no other model folder,
/// root or excluded location. Otherwise each weight file is offered on its own.
public struct PlainFolderFinder: ModelFinder {
    public let tool: Tool
    public let roots: [URL]
    /// When set, a model is the folder this many levels below the root (LM Studio: `publisher/model` = 2).
    let groupDepth: Int?
    let excluding: [URL]

    /// Non-weight content tolerated inside a model folder (READMEs, tokenizers, configs).
    static let maxSidecarBytes: Int64 = 64 * 1024 * 1024

    public init(tool: Tool, roots: [URL], groupDepth: Int? = nil, excluding: [URL] = []) {
        self.tool = tool
        self.roots = existingFolders(roots)
        self.groupDepth = groupDepth
        self.excluding = excluding.map(\.resolvedRoot)
    }

    /// Skips models inside excluded folders, which another finder owns.
    public func claims(_ item: ModelItem) -> Bool {
        item.tool == tool && roots.contains { item.primaryPath.isWithin($0) }
            && !excluding.contains { item.primaryPath.isWithin($0) }
    }

    public func scan() -> [ModelItem] {
        roots.flatMap { root in candidates(in: root).map(makeItem) }
    }

    /// A model is exactly the file or folder shown in its row, so that is what goes.
    public func filesToDelete(for items: [ModelItem]) -> [ModelItem.ID: [URL]] {
        Dictionary(items.map { ($0.id, [$0.primaryPath]) }, uniquingKeysWith: { a, _ in a })
    }

    /// A model to offer: either a single weight file or a folder of them.
    private struct Candidate {
        let url: URL
        let files: [URL]
        var isFile: Bool { files == [url] }
    }

    private func candidates(in root: URL) -> [Candidate] {
        let groups = Dictionary(grouping: modelFiles(in: root)) { groupURL(for: $0, root: root) }
        let folders = groups.keys.filter { groups[$0] != [$0] }
        return groups.flatMap { url, files -> [Candidate] in
            let isFolder = groups[url] != [url]
            if isFolder && !isSafeModelFolder(url, files: files, root: root, otherFolders: folders) {
                return files.map { Candidate(url: $0, files: [$0]) }
            }
            return [Candidate(url: url, files: files)]
        }
    }

    private func isSafeModelFolder(_ folder: URL, files: [URL], root: URL, otherFolders: [URL]) -> Bool {
        if folder == root { return false }
        if otherFolders.contains(where: { $0 != folder && $0.isWithin(folder) }) { return false }
        if (excluding + roots).contains(where: { $0 != folder && $0.isWithin(folder) }) { return false }
        let modelBytes = files.reduce(Int64(0)) { $0 + DiskSize.allocatedSize(of: $1) }
        let sidecarBytes = DiskSize.allocatedSize(of: folder) - modelBytes
        return sidecarBytes <= min(Self.maxSidecarBytes, modelBytes / 4)
    }

    /// Weight files (and Core ML bundles) under `root`, skipping hidden items, symlinks and exclusions.
    private func modelFiles(in root: URL) -> [URL] {
        var result: [URL] = []
        guard let e = FileManager.default.enumerator(
            at: root, includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
            options: [], errorHandler: { _, _ in true }) else { return [] }

        while let url = (e.nextObject() as? URL)?.canonical {
            if excluding.contains(url) { e.skipDescendants(); continue }
            let v = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
            if v?.isSymbolicLink == true || url.lastPathComponent.hasPrefix(".") {
                if v?.isDirectory == true { e.skipDescendants() }
                continue
            }
            let isBundle = ModelFileKind.isBundle(url)
            if v?.isDirectory == true && !isBundle { continue }
            if isBundle { e.skipDescendants() }
            if ModelFileKind.isModelFile(url) { result.append(url) }
        }
        return result
    }

    /// The model a file belongs to: the folder at `groupDepth`, else its parent folder,
    /// or the file itself when it sits directly in the root (or above `groupDepth`).
    private func groupURL(for file: URL, root: URL) -> URL {
        let rel = Array(file.pathComponents.dropFirst(root.pathComponents.count))
        if let depth = groupDepth {
            guard rel.count > depth else { return file }
            return rel.prefix(depth).reduce(root) { $0.appendingPathComponent($1) }.canonical
        }
        let parent = file.deletingLastPathComponent().canonical
        return parent == root ? file : parent
    }

    private func makeItem(_ c: Candidate) -> ModelItem {
        let m = DiskMeasurement.of(c.url)
        let name = c.isFile ? c.url.deletingPathExtension().lastPathComponent : c.url.lastPathComponent
        let format = ModelFileKind.format(fileNames: c.files.map(\.lastPathComponent), modelName: name)
        return ModelItem(
            name: name, tool: tool, format: format,
            sizeBytes: m.bytes, modified: m.modified, lastUsed: m.lastUsed,
            primaryPath: c.url,
            webPage: nil)   // a plain file's name doesn't point to any known page
    }
}
