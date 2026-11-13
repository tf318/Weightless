import Foundation

extension Tool {
    public static let whisper = Tool(id: "whisper", name: "Whisper", symbolName: "waveform", accent: .pink)
}

extension PlainFolderFinder {
    /// Models the openai-whisper Python package downloads.
    static func whisper(in env: ToolEnvironment) -> PlainFolderFinder {
        PlainFolderFinder(tool: .whisper, roots: [env.path(".cache/whisper")])
    }
}
