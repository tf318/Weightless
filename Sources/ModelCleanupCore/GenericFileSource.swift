import Foundation

/// Finds model files under folders and groups them into models by their containing folder.
/// Covers most tools that store plain weight files (LM Studio, llama.cpp, Jan, GPT4All, user folders…).
public struct GenericFileSource: ModelSource {
    public let id: String
    public let displayName: String
    public let roots: [URL]
    /// When set, a model is the folder this many levels below the root (LM Studio: `publisher/model` = 2).
    let groupDepth: Int?
    let excluding: [URL]

    public init(id: String, displayName: String, roots: [URL], groupDepth: Int? = nil, excluding: [URL] = []) {
        self.id = id
        self.displayName = displayName
        self.roots = roots.map(\.canonical)
        self.groupDepth = groupDepth
        self.excluding = excluding.map(\.canonical)
    }

    public func scan(minSize: Int64) -> [ModelItem] {
        var seen = Set<UInt64>()
        return roots.flatMap { root in
            groups(in: root).compactMap { group, files in
                makeItem(group: group, files: files, root: root, minSize: minSize, seen: &seen)
            }
        }
    }

    /// Model group URL → model files it contains.
    private func groups(in root: URL) -> [URL: [URL]] {
        var result: [URL: [URL]] = [:]
        guard let e = FileManager.default.enumerator(
            at: root, includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
            options: [], errorHandler: { _, _ in true }) else { return [:] }

        while let url = (e.nextObject() as? URL)?.canonical {
            if excluding.contains(url) { e.skipDescendants(); continue }
            let v = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
            if v?.isSymbolicLink == true || url.lastPathComponent.hasPrefix(".") {
                if v?.isDirectory == true { e.skipDescendants() }
                continue
            }
            let isPackage = ModelFileKind.packageExtensions.contains(url.pathExtension.lowercased())
            if v?.isDirectory == true && !isPackage { continue }
            if isPackage { e.skipDescendants() }
            guard ModelFileKind.isModelFile(url) else { continue }
            result[groupURL(for: url, root: root), default: []].append(url)
        }
        return result
    }

    private func groupURL(for file: URL, root: URL) -> URL {
        let rel = Array(file.pathComponents.dropFirst(root.pathComponents.count))
        if let depth = groupDepth, rel.count > depth {
            return rel.prefix(depth).reduce(root) { $0.appendingPathComponent($1) }.canonical
        }
        let parent = file.deletingLastPathComponent().canonical
        return parent == root ? file : parent
    }

    private func makeItem(group: URL, files: [URL], root: URL, minSize: Int64,
                          seen: inout Set<UInt64>) -> ModelItem? {
        let m = DiskMeasurement.of([group], seen: &seen)
        guard m.bytes >= minSize else { return nil }
        let isFile = group == files.first && files.count == 1
        let name = isFile ? group.deletingPathExtension().lastPathComponent : group.lastPathComponent
        let format = ModelFileKind.format(fileNames: files.map(\.lastPathComponent), modelName: name)
        return ModelItem(
            name: name, sourceID: id, sourceName: displayName, format: format,
            sizeBytes: m.bytes, modified: m.modified, lastUsed: m.lastUsed,
            primaryPath: group, deletion: .paths([group]), note: ModelFileKind.note(for: format))
    }
}
