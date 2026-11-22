import Foundation

extension Tool {
    public static let anythingLLM = Tool(id: "anythingllm", name: "AnythingLLM",
                                         symbolName: "bubble.left.and.text.bubble.right", accent: .blue)
}

enum AnythingLLM {
    /// AnythingLLM Desktop's `storage/models` folder holds three kinds of model. Its built-in
    /// engine (Lemonade, from version 1.18) uses the Hugging Face layout in `embedded-lemonade`.
    /// Older versions kept chat models as plain files in `downloaded`. Search and speech models
    /// sit in `<org>/<name>` folders.
    static func finders(in env: ToolEnvironment) -> [any ModelFinder] {
        let models = env.path("Library/Application Support/anythingllm-desktop/storage/models")
        let lemonade = models.appending(path: "embedded-lemonade")
        let downloaded = models.appending(path: "downloaded")
        return [
            HuggingFaceFinder(tool: .anythingLLM, root: lemonade),
            PlainFolderFinder(tool: .anythingLLM, roots: [downloaded]),
            PlainFolderFinder(tool: .anythingLLM, roots: [models], groupDepth: 2, excluding: [lemonade, downloaded]),
        ]
    }
}
