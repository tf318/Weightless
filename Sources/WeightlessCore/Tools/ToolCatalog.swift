import Foundation

/// The list of tools Weightless knows about. Each tool's details live in its own file in this folder.
/// To add a tool, add its file, then add its finder to `builtInFinders`.
public enum ToolCatalog {
    /// Every known tool's finder, leaving out tools with no folders on this Mac.
    public static func builtInFinders(in env: ToolEnvironment = .live) -> [any ModelFinder] {
        let finders: [any ModelFinder] = [
            PlainFolderFinder.lmStudio(in: env),
            OllamaFinder.standard(in: env),
            HuggingFaceFinder.standard(in: env),
            PlainFolderFinder.llamaCpp(in: env),
            PlainFolderFinder.jan(in: env),
            PlainFolderFinder.gpt4All(in: env),
            PlainFolderFinder.whisper(in: env),
        ]
        return finders.filter { !$0.roots.isEmpty }
    }

    /// The known tools' finders, plus one for your own folders.
    public static func allFinders(userFolders folders: [URL], in env: ToolEnvironment = .live) -> [any ModelFinder] {
        let builtIn = builtInFinders(in: env)
        return builtIn + [PlainFolderFinder.userFolders(folders, excluding: builtIn.flatMap(\.roots))]
    }
}
