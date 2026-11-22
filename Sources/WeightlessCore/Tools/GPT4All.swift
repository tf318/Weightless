import Foundation

extension Tool {
    public static let gpt4All = Tool(id: "gpt4all", name: "GPT4All", symbolName: "sparkles", accent: .purple)
}

extension PlainFolderFinder {
    /// The chat app's folder, a folder chosen in its settings (`modelPath`, or `modelPaths` in
    /// older versions), and the Python package's cache.
    static func gpt4All(in env: ToolEnvironment) -> PlainFolderFinder {
        let chosen = SettingsFiles.url(SettingsFiles.ini(env.path(".config/gpt4all.io/GPT4All.ini"),
                                                         keys: ["modelPath", "modelPaths"]))
        return PlainFolderFinder(tool: .gpt4All, roots: [
            env.path("Library/Application Support/nomic.ai/GPT4All"),
            env.path(".cache/gpt4all"),
        ] + [chosen].compactMap { $0 })
    }
}
