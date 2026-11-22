import Foundation

extension Tool {
    public static let jan = Tool(id: "jan", name: "Jan", symbolName: "bubble.left.and.bubble.right", accent: .teal)
}

extension PlainFolderFinder {
    /// Jan has stored models in four layouts over its versions:
    /// `~/jan/models/<id>/` up to 0.5.2, then `data/models/` up to about 0.6.5,
    /// then `data/llamacpp/models/<org>/<repo>/`, plus `data/mlx/models/<id>/`.
    /// The data folder can be moved, which `settings.json` or `$JAN_DATA_FOLDER` records.
    static func jan(in env: ToolEnvironment) -> [PlainFolderFinder] {
        let support = env.path("Library/Application Support")
        let movedTo = [support.appending(path: "Jan/settings.json"), support.appending(path: "jan.ai.app/settings.json")]
            .compactMap { SettingsFiles.url(SettingsFiles.json($0, key: "data_folder")) }
        let data = [support.appending(path: "Jan/data")] + movedTo
            + [env.folder(fromVariable: "JAN_DATA_FOLDER")].compactMap { $0 }
        func inEach(_ sub: String) -> [URL] { data.map { $0.appending(path: sub) } }
        return [
            PlainFolderFinder(tool: .jan, roots: inEach("llamacpp/models"), groupDepth: 2),
            PlainFolderFinder(tool: .jan, roots: inEach("mlx/models"), groupDepth: 1),
            PlainFolderFinder(tool: .jan, roots: inEach("models")),
            PlainFolderFinder(tool: .jan, roots: [env.path("jan/models")], groupDepth: 1),
        ]
    }
}
