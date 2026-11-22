import Foundation

/// The list of tools Weightless knows about. Each tool's details live in its own file in this folder.
/// To add a tool, add its file, then add its finders to `builtInFinders`.
public enum ToolCatalog {
    /// Every known tool's finder, leaving out tools with no folders on this Mac.
    public static func builtInFinders(in env: ToolEnvironment = .live) -> [any ModelFinder] {
        var finders: [any ModelFinder] = [PlainFolderFinder.lmStudio(in: env)]
        finders += OllamaFinder.stores(in: env) as [any ModelFinder]
        finders.append(HuggingFaceFinder.standard(in: env))
        finders += LlamaCpp.finders(in: env)
        finders += PlainFolderFinder.jan(in: env) as [any ModelFinder]
        finders.append(PlainFolderFinder.gpt4All(in: env))
        finders.append(PlainFolderFinder.whisper(in: env))
        finders.append(PlainFolderFinder.macWhisper(in: env))
        finders += AnythingLLM.finders(in: env)
        finders.append(DrawThingsFinder.standard(in: env))
        return finders.filter { !$0.roots.isEmpty }
    }

    /// The known tools' finders, plus one for your own folders.
    public static func allFinders(userFolders folders: [URL], in env: ToolEnvironment = .live) -> [any ModelFinder] {
        let builtIn = builtInFinders(in: env)
        return builtIn + [PlainFolderFinder.userFolders(folders, excluding: builtIn.flatMap(\.roots))]
    }
}
