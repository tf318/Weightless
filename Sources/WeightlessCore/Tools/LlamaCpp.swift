import Foundation

extension Tool {
    public static let llamaCpp = Tool(id: "llamacpp", name: "llama.cpp", symbolName: "terminal", accent: .green)
}

enum LlamaCpp {
    /// Files llama.cpp downloads with `-hf`, in `$LLAMA_CACHE` or its cache folder. Before
    /// build b8498 it saved plain files there. Newer builds use the Hugging Face layout, in
    /// `$LLAMA_CACHE` when set, otherwise in the shared Hugging Face cache. They leave the old
    /// plain files behind, so both layouts are scanned.
    static func finders(in env: ToolEnvironment) -> [any ModelFinder] {
        let caches = existingFolders([env.folder(fromVariable: "LLAMA_CACHE"), env.path("Library/Caches/llama.cpp")]
            .compactMap { $0 })
        return caches.flatMap { cache -> [any ModelFinder] in
            let hubFolders = ((try? FileManager.default.contentsOfDirectory(at: cache, includingPropertiesForKeys: nil)) ?? [])
                .filter { $0.lastPathComponent.hasPrefix("models--") }
            return [PlainFolderFinder(tool: .llamaCpp, roots: [cache], excluding: hubFolders),
                    HuggingFaceFinder(tool: .llamaCpp, root: cache)]
        }
    }
}
