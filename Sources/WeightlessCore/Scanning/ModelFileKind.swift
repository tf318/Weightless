import Foundation

/// Recognises model weight files and infers a model's format from its files.
enum ModelFileKind {
    static let extensions: Set<String> = [
        "gguf", "safetensors", "bin", "pt", "pth", "ckpt", "npz",
        "mlmodel", "mlmodelc", "mlpackage", "onnx",
    ]
    /// Bundle-like directories that count as a single model file.
    static let packageExtensions: Set<String> = ["mlmodelc", "mlpackage"]

    static func isModelFile(_ url: URL) -> Bool {
        extensions.contains(url.pathExtension.lowercased())
    }

    /// `fileNames` are the names of files inside the model; `modelName` is its folder/file name.
    static func format(fileNames: [String], modelName: String) -> ModelFormat {
        let exts = Set(fileNames.map { ($0 as NSString).pathExtension.lowercased() })
        let lowerName = modelName.lowercased()
        if exts.contains("gguf") { return .gguf }
        if fileNames.contains(where: { $0.lowercased().contains("ggml") && $0.lowercased().hasSuffix(".bin") }) {
            return .ggml
        }
        if exts.contains("npz") || (exts.contains("safetensors") && lowerName.contains("mlx")) { return .mlx }
        if exts.contains("safetensors") { return .safetensors }
        if !exts.isDisjoint(with: ["mlmodel", "mlmodelc", "mlpackage"]) { return .coreml }
        if exts.contains("onnx") { return .onnx }
        if !exts.isDisjoint(with: ["bin", "pt", "pth", "ckpt"]) { return .pytorch }
        return .other
    }

    /// The format a weight file's first four bytes reveal, if they match a known one.
    static func format(ofFileHeader url: URL) -> ModelFormat? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard let bytes = try? handle.read(upToCount: 4), bytes.count == 4 else { return nil }
        switch String(decoding: bytes, as: UTF8.self) {
        case "GGUF": return .gguf
        case "lmgg", "fmgg", "tjgg": return .ggml   // the three GGML versions, stored backwards
        default: return nil
        }
    }

    /// Extra context worth showing the user for a format, if any.
    static func note(for format: ModelFormat) -> String? {
        format == .ggml ? "Legacy GGML format. Current tools can’t load it." : nil
    }
}
