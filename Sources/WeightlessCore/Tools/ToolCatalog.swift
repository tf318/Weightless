import Foundation

/// The tools Weightless knows about and where each keeps its models.
///
/// To add a tool that stores plain model files, add a `Tool` and one entry to `plainFolderTools`.
/// A tool with its own storage layout, such as Ollama, gets its own `ModelSource` type.
public enum ToolCatalog {
    public static func builtInSources(in env: ToolEnvironment = .live) -> [any ModelSource] {
        let sources: [any ModelSource] = [
            GenericFileSource(tool: .lmStudio, roots: existing(lmStudioFolders(in: env)), groupDepth: 2),
            OllamaSource(root: OllamaSource.defaultRoot(in: env)),
            HuggingFaceHubSource(root: HuggingFaceHubSource.defaultRoot(in: env)),
        ] + plainFolderTools(in: env).map { tool, folders in
            GenericFileSource(tool: tool, roots: existing(folders))
        }
        return sources.filter { !existing($0.roots).isEmpty }
    }

    /// Every finder: the known tools plus the user's own folders.
    public static func allSources(userFolders folders: [URL], in env: ToolEnvironment = .live) -> [any ModelSource] {
        let builtIn = builtInSources(in: env)
        return builtIn + [userFolders(folders, excluding: builtIn.flatMap(\.roots))]
    }

    /// Folders the user added. Folders that belong to a known tool are skipped, so nothing is listed twice.
    public static func userFolders(_ folders: [URL], excluding: [URL]) -> any ModelSource {
        GenericFileSource(tool: .userFolders, roots: existing(folders), excluding: excluding)
    }

    /// Tools that keep models as ordinary files in a folder.
    static func plainFolderTools(in env: ToolEnvironment) -> [(Tool, [URL])] {
        [
            (.llamaCpp, [env.folder(fromVariable: "LLAMA_CACHE") ?? env.path("Library/Caches/llama.cpp")]),
            (.jan, [env.path("Library/Application Support/Jan/data/models"), env.path("jan/models")]),
            (.gpt4All, [env.path("Library/Application Support/nomic.ai/GPT4All")]),
            (.whisper, [env.path(".cache/whisper")]),
        ]
    }

    /// LM Studio's current and older folders, plus any download folder set in LM Studio.
    static func lmStudioFolders(in env: ToolEnvironment) -> [URL] {
        var folders = [env.path(".lmstudio/models"), env.path(".cache/lm-studio/models")]
        let settings = env.path(".lmstudio/settings.json")
        if let data = try? Data(contentsOf: settings),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let path = json["downloadsFolder"] as? String, !path.isEmpty {
            folders.append(URL(filePath: (path as NSString).expandingTildeInPath))
        }
        return folders
    }

    /// Existing folders, links resolved, with duplicates and folders inside another listed
    /// folder removed (the outer folder already covers them).
    static func existing(_ urls: [URL]) -> [URL] {
        let dirs = urls.map(\.resolvedRoot).filter { url in
            var isDir: ObjCBool = false
            return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue
        }
        var result: [URL] = []
        for url in dirs where !result.contains(where: { url.isWithin($0) }) {
            result.removeAll { $0.isWithin(url) }
            result.append(url)
        }
        return result
    }
}

extension Tool {
    public static let lmStudio = Tool(id: "lmstudio", name: "LM Studio", symbolName: "cpu", accent: .indigo)
    public static let llamaCpp = Tool(id: "llamacpp", name: "llama.cpp", symbolName: "terminal", accent: .green)
    public static let jan = Tool(id: "jan", name: "Jan", symbolName: "bubble.left.and.bubble.right", accent: .teal)
    public static let gpt4All = Tool(id: "gpt4all", name: "GPT4All", symbolName: "sparkles", accent: .purple)
    public static let whisper = Tool(id: "whisper", name: "Whisper", symbolName: "waveform", accent: .pink)
    public static let userFolders = Tool(id: "user", name: "Your folders", symbolName: "folder",
                                         accent: .gray, isUserFolder: true)
}
