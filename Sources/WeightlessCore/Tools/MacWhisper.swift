import Foundation

extension Tool {
    public static let macWhisper = Tool(id: "macwhisper", name: "MacWhisper", symbolName: "mic", accent: .red)
}

extension PlainFolderFinder {
    /// MacWhisper's `Models` folder. The App Store version, sold as Whisper Transcription,
    /// keeps its own copy inside its sandbox container.
    static func macWhisper(in env: ToolEnvironment) -> PlainFolderFinder {
        PlainFolderFinder(tool: .macWhisper, roots: [
            env.path("Library/Application Support/MacWhisper/Models"),
            env.path("Library/Containers/com.goodsnooze.MacWhisper/Data/Library/Application Support/MacWhisper/Models"),
        ])
    }
}
