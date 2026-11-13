import Foundation

extension Tool {
    public static let userFolders = Tool(id: "user", name: "Your folders", symbolName: "folder",
                                         accent: .gray, isUserFolder: true)
}

extension PlainFolderFinder {
    /// Folders you added. Folders that belong to a known tool are skipped, so nothing is listed twice.
    static func userFolders(_ folders: [URL], excluding: [URL]) -> PlainFolderFinder {
        PlainFolderFinder(tool: .userFolders, roots: folders, excluding: excluding)
    }
}
