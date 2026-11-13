import Foundation

extension Tool {
    public static let llamaCpp = Tool(id: "llamacpp", name: "llama.cpp", symbolName: "terminal", accent: .green)
}

extension PlainFolderFinder {
    /// Files llama.cpp downloads with `-hf`: `$LLAMA_CACHE`, else its cache folder.
    static func llamaCpp(in env: ToolEnvironment) -> PlainFolderFinder {
        PlainFolderFinder(tool: .llamaCpp,
                          roots: [env.folder(fromVariable: "LLAMA_CACHE") ?? env.path("Library/Caches/llama.cpp")])
    }
}
