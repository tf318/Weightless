import Foundation

extension Tool {
    public static let whisper = Tool(id: "whisper", name: "Whisper", symbolName: "waveform", accent: .pink)
}

extension PlainFolderFinder {
    /// Models the openai-whisper Python package downloads, in `$XDG_CACHE_HOME/whisper`
    /// or `~/.cache/whisper`.
    static func whisper(in env: ToolEnvironment) -> PlainFolderFinder {
        let cache = env.folder(fromVariable: "XDG_CACHE_HOME") ?? env.path(".cache")
        return PlainFolderFinder(tool: .whisper, roots: [cache.appending(path: "whisper")])
    }
}
