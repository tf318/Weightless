import Foundation

extension Tool {
    public static let drawThings = Tool(id: "drawthings", name: "Draw Things", symbolName: "paintbrush.pointed", accent: .cyan)
}

/// Draw Things, an image generator. It keeps each model as a `.ckpt` file in its own format,
/// often with a `<name>.ckpt-tensordata` companion that must go with it. Both builds share
/// one sandbox container.
public struct DrawThingsFinder: ModelFinder {
    public let tool = Tool.drawThings
    public let roots: [URL]

    public init(root: URL) { roots = existingFolders([root]) }

    static func standard(in env: ToolEnvironment) -> DrawThingsFinder {
        DrawThingsFinder(root: env.path("Library/Containers/com.liuliu.draw-things/Data/Documents/Models"))
    }

    public func scan() -> [ModelItem] {
        roots.flatMap { root in
            let files = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
            return files.map(\.canonical).filter { $0.pathExtension == "ckpt" }.map { file in
                var seen = Set<UInt64>()
                let both = DiskMeasurement.of(Self.files(of: file), seen: &seen)
                return ModelItem(name: file.deletingPathExtension().lastPathComponent, tool: tool, format: .other,
                                 sizeBytes: both.bytes, modified: both.modified, lastUsed: both.lastUsed,
                                 primaryPath: file, webPage: nil)
            }
        }
    }

    public func filesToDelete(for items: [ModelItem]) -> [ModelItem.ID: [URL]] {
        Dictionary(items.map { ($0.id, Self.files(of: $0.primaryPath)) }, uniquingKeysWith: { a, _ in a })
    }

    /// The model file and its companion, when there is one.
    private static func files(of model: URL) -> [URL] {
        let companion = model.deletingLastPathComponent().appending(path: model.lastPathComponent + "-tensordata").canonical
        return FileManager.default.fileExists(atPath: companion.path) ? [model, companion] : [model]
    }
}
