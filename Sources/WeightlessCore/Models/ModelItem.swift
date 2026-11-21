import Foundation

/// The on-disk format family of a model, used for display and filtering.
public enum ModelFormat: String, Sendable, CaseIterable {
    case gguf, ggml, mlx, safetensors, pytorch, coreml, onnx, other

    public var displayName: String {
        switch self {
        case .gguf: "GGUF"
        case .ggml: "GGML"
        case .mlx: "MLX"
        case .safetensors: "Safetensors"
        case .pytorch: "PyTorch"
        case .coreml: "Core ML"
        case .onnx: "ONNX"
        case .other: "Other"
        }
    }

    /// A fact worth knowing about the format itself, whichever tool's file it is.
    public var note: String? {
        self == .ggml ? "GGML format. llama.cpp replaced it with GGUF in 2023." : nil
    }
}

/// A model's page on the web, where you can read what it does. `site` is the tool whose
/// website hosts the page, so its name comes from the one place tools are described.
public struct WebPage: Hashable, Sendable {
    public let site: Tool
    public let url: URL

    public init(site: Tool, url: URL) {
        self.site = site
        self.url = url
    }
}

/// One logical model as the user thinks of it (not one file).
public struct ModelItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let tool: Tool
    public let format: ModelFormat
    /// Bytes freed if this model is deleted.
    public let sizeBytes: Int64
    public let modified: Date?
    /// Best-effort: latest content access date of the model's files.
    public let lastUsed: Date?
    /// Path shown to the user and revealed in Finder.
    public let primaryPath: URL
    /// A fact only the finder knows, such as how much of an Ollama model is shared.
    public let note: String?
    public let webPage: WebPage?

    public init(name: String, tool: Tool, format: ModelFormat,
                sizeBytes: Int64, modified: Date?, lastUsed: Date?, primaryPath: URL,
                webPage: WebPage?, note: String? = nil) {
        self.id = "\(tool.id):\(primaryPath.path)"
        self.name = name
        self.tool = tool
        self.format = format
        self.sizeBytes = sizeBytes
        self.modified = modified
        self.lastUsed = lastUsed
        self.primaryPath = primaryPath
        self.note = note
        self.webPage = webPage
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

extension ModelItem {
    /// Everything worth showing under the model's name: the finder's note, then the format's.
    public var notes: [String] {
        [note, format.note].compactMap { $0 }
    }
}

extension Collection<ModelItem> {
    /// The space these models take up together.
    public var totalBytes: Int64 { reduce(0) { $0 + $1.sizeBytes } }
}

extension ModelItem {
    /// The note for a model that shares files with others, which deleting it won't free.
    public static func sharedNote(bytes: Int64) -> String? {
        bytes > 0 ? "\(DiskSize.format(bytes)) shared with other models" : nil
    }
}
