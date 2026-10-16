import Foundation

/// The on-disk format family of a model, used for display and filtering.
public enum ModelFormat: String, Sendable, CaseIterable {
    case gguf, ggml, mlx, safetensors, pytorch, coreml, onnx, ollama, other

    public var displayName: String {
        switch self {
        case .gguf: "GGUF"
        case .ggml: "GGML"
        case .mlx: "MLX"
        case .safetensors: "Safetensors"
        case .pytorch: "PyTorch"
        case .coreml: "Core ML"
        case .onnx: "ONNX"
        case .ollama: "Ollama"
        case .other: "Other"
        }
    }
}

/// Exactly what deleting a model means. Carried by the item, so the deleter
/// never needs to know which tool produced it.
public enum Deletion: Hashable, Sendable {
    /// Remove these files or directories.
    case paths([URL])
    /// Remove an Ollama manifest plus any blobs no other manifest still references.
    case ollamaManifest(root: URL, manifest: URL, modelName: String)
}

/// One logical model as the user thinks of it (not one file).
public struct ModelItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let sourceID: String
    public let sourceName: String
    public let format: ModelFormat
    /// Bytes freed if this model is deleted.
    public let sizeBytes: Int64
    public let modified: Date?
    /// Best-effort: latest content access date of the model's files.
    public let lastUsed: Date?
    /// Path shown to the user and revealed in Finder.
    public let primaryPath: URL
    public let deletion: Deletion
    public let note: String?

    public init(name: String, sourceID: String, sourceName: String, format: ModelFormat,
                sizeBytes: Int64, modified: Date?, lastUsed: Date?, primaryPath: URL,
                deletion: Deletion, note: String? = nil) {
        self.id = "\(sourceID):\(primaryPath.path)"
        self.name = name
        self.sourceID = sourceID
        self.sourceName = sourceName
        self.format = format
        self.sizeBytes = sizeBytes
        self.modified = modified
        self.lastUsed = lastUsed
        self.primaryPath = primaryPath
        self.deletion = deletion
        self.note = note
    }
}

extension ModelItem {
    /// How long a model can sit unread before the app marks it as a candidate for deletion.
    public static let staleAfter: TimeInterval = 90 * 24 * 3600

    /// True when the model's files were last read more than `staleAfter` ago.
    /// A model with no known date is never marked.
    public func isStale(asOf now: Date = .now) -> Bool {
        guard let lastUsed else { return false }
        return now.timeIntervalSince(lastUsed) > Self.staleAfter
    }
}
