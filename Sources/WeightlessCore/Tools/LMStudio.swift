import Foundation

extension Tool {
    public static let lmStudio = Tool(id: "lmstudio", name: "LM Studio", symbolName: "cpu", accent: .indigo)
}

extension PlainFolderFinder {
    /// LM Studio keeps each model in `publisher/model/`. Its home folder is the one named in
    /// `~/.lmstudio-home-pointer`, the old `~/.cache/lm-studio` from version 0.2, or `~/.lmstudio`.
    /// Each home has a `models` folder, or the download folder set in its `settings.json`.
    static func lmStudio(in env: ToolEnvironment) -> PlainFolderFinder {
        let pointer = SettingsFiles.url(try? String(contentsOf: env.path(".lmstudio-home-pointer"), encoding: .utf8))
        let homes = [pointer, env.path(".cache/lm-studio"), env.path(".lmstudio")].compactMap { $0 }
        let folders = homes.flatMap { home in
            [home.appending(path: "models"),
             SettingsFiles.url(SettingsFiles.json(home.appending(path: "settings.json"), key: "downloadsFolder"))]
                .compactMap { $0 }
        }
        return PlainFolderFinder(tool: .lmStudio, roots: folders, groupDepth: 2)
    }
}
