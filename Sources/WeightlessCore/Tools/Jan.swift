import Foundation

extension Tool {
    public static let jan = Tool(id: "jan", name: "Jan", symbolName: "bubble.left.and.bubble.right", accent: .teal)
}

extension PlainFolderFinder {
    static func jan(in env: ToolEnvironment) -> PlainFolderFinder {
        PlainFolderFinder(tool: .jan, roots: [
            env.path("Library/Application Support/Jan/data/models"),
            env.path("jan/models"),
        ])
    }
}
