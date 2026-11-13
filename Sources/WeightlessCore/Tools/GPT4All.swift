import Foundation

extension Tool {
    public static let gpt4All = Tool(id: "gpt4all", name: "GPT4All", symbolName: "sparkles", accent: .purple)
}

extension PlainFolderFinder {
    static func gpt4All(in env: ToolEnvironment) -> PlainFolderFinder {
        PlainFolderFinder(tool: .gpt4All, roots: [env.path("Library/Application Support/nomic.ai/GPT4All")])
    }
}
