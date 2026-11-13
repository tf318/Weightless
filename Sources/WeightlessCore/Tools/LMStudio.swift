import Foundation

extension Tool {
    public static let lmStudio = Tool(id: "lmstudio", name: "LM Studio", symbolName: "cpu", accent: .indigo)
}

extension PlainFolderFinder {
    /// LM Studio keeps each model in `publisher/model/`, in its current folder, its older one,
    /// or a download folder chosen in LM Studio's settings.
    static func lmStudio(in env: ToolEnvironment) -> PlainFolderFinder {
        var folders = [env.path(".lmstudio/models"), env.path(".cache/lm-studio/models")]
        if let data = try? Data(contentsOf: env.path(".lmstudio/settings.json")),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let path = json["downloadsFolder"] as? String, !path.isEmpty {
            folders.append(URL(filePath: (path as NSString).expandingTildeInPath))
        }
        return PlainFolderFinder(tool: .lmStudio, roots: folders, groupDepth: 2)
    }
}
