import Foundation

public enum DeleteMode: String, Sendable {
    case trash, permanent
}

/// A file moved to the Trash, remembered so it can be put back.
public struct TrashedFile: Hashable, Sendable {
    public let original: URL
    public let trashed: URL
}

public struct DeleteResult: Sendable {
    public let item: ModelItem
    public let error: String?
    public let trashed: [TrashedFile]

    public init(item: ModelItem, error: String?, trashed: [TrashedFile]) {
        self.item = item
        self.error = error
        self.trashed = trashed
    }
}

/// Deletes models by asking the finder that found each one which files to remove.
/// It knows nothing about any tool. It refuses a model no finder claims, and it never
/// removes a file outside the claiming finder's folders.
public enum Deleter {
    /// Moves a file to the Trash and returns where it went. Passed in so tests never touch
    /// your real Trash. Permanent deletes and restores need no stand-in, because tests only
    /// ever run them on throwaway folders.
    public typealias Trasher = @Sendable (URL) throws -> URL

    public static let systemTrash: Trasher = { url in
        var result: NSURL?
        try FileManager.default.trashItem(at: url, resultingItemURL: &result)
        return (result as URL?) ?? url
    }

    public static func delete(_ items: [ModelItem], using finders: [any ModelFinder], mode: DeleteMode,
                              trash: Trasher = systemTrash) -> [DeleteResult] {
        let plan = plannedFiles(for: items, using: finders)
        return items.map { item in
            guard let files = plan[item.id] else {
                return DeleteResult(item: item, error: "No longer found where it was scanned", trashed: [])
            }
            return remove(files, item: item, mode: mode, trash: trash)
        }
    }

    /// Puts trashed files back where they came from. Returns error messages (empty on success).
    public static func restore(_ results: [DeleteResult]) -> [String] {
        results.flatMap(\.trashed).compactMap { file in
            do {
                try FileManager.default.createDirectory(
                    at: file.original.deletingLastPathComponent(), withIntermediateDirectories: true)
                try FileManager.default.moveItem(at: file.trashed, to: file.original)
                return nil
            } catch {
                return "\(file.original.lastPathComponent): \(error.localizedDescription)"
            }
        }
    }

    /// Each claimed model's files. A finder claims a model it found, inside one of its folders,
    /// and may only name files inside those folders.
    static func plannedFiles(for items: [ModelItem], using finders: [any ModelFinder]) -> [ModelItem.ID: [URL]] {
        var plan: [ModelItem.ID: [URL]] = [:]
        for finder in finders {
            func isInside(_ url: URL) -> Bool { finder.roots.contains { url.isWithin($0) } }
            let claimed = items.filter { $0.tool == finder.tool && isInside($0.primaryPath) }
            guard !claimed.isEmpty else { continue }
            for (id, files) in finder.filesToDelete(for: claimed) {
                plan[id] = files.filter(isInside)
            }
        }
        return plan
    }

    private static func remove(_ urls: [URL], item: ModelItem, mode: DeleteMode,
                               trash: Trasher) -> DeleteResult {
        var trashed: [TrashedFile] = []
        var errors: [String] = []
        var removedAny = false
        for url in urls where FileManager.default.fileExists(atPath: url.path) {
            do {
                switch mode {
                case .trash: trashed.append(TrashedFile(original: url, trashed: try trash(url)))
                case .permanent: try FileManager.default.removeItem(at: url)
                }
                removedAny = true
            } catch {
                errors.append(error.localizedDescription)
            }
        }
        if !removedAny && errors.isEmpty { errors.append("Already removed") }
        return DeleteResult(item: item, error: errors.isEmpty ? nil : errors.joined(separator: "; "),
                            trashed: trashed)
    }

}
