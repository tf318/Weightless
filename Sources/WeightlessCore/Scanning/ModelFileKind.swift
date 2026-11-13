import Foundation

/// Recognises model weight files and works out a model's format from them.
enum ModelFileKind {
    /// Each weight-file extension and the format it suggests. Core ML bundles are folders
    /// that count as one file.
    private static let formats: [String: (format: ModelFormat, isBundle: Bool)] = [
        "gguf": (.gguf, false), "safetensors": (.safetensors, false), "npz": (.mlx, false),
        "onnx": (.onnx, false),
        "bin": (.pytorch, false), "pt": (.pytorch, false), "pth": (.pytorch, false), "ckpt": (.pytorch, false),
        "mlmodel": (.coreml, false), "mlmodelc": (.coreml, true), "mlpackage": (.coreml, true),
    ]

    static func isModelFile(_ url: URL) -> Bool { formats[url.pathExtension.lowercased()] != nil }

    static func isBundle(_ url: URL) -> Bool { formats[url.pathExtension.lowercased()]?.isBundle == true }

    /// The format of a model made of these files. `modelName` is its folder or file name,
    /// which marks MLX conversions of safetensors models.
    static func format(fileNames: [String], modelName: String) -> ModelFormat {
        let found = Set(fileNames.compactMap { formats[($0 as NSString).pathExtension.lowercased()]?.format })
        if found.contains(.gguf) { return .gguf }
        if fileNames.contains(where: { $0.lowercased().contains("ggml") && $0.lowercased().hasSuffix(".bin") }) {
            return .ggml
        }
        if found.contains(.mlx) || (found.contains(.safetensors) && modelName.lowercased().contains("mlx")) {
            return .mlx
        }
        for format in [ModelFormat.safetensors, .coreml, .onnx, .pytorch] where found.contains(format) {
            return format
        }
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
}
