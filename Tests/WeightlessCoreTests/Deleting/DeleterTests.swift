import Foundation
import Testing
@testable import WeightlessCore

/// Moves files into a temp folder instead of the user's real Trash.
func fakeTrash() throws -> Deleter.Trasher {
    let bin = try makeTempDir()
    return { url in
        let dest = bin.appendingPathComponent(UUID().uuidString + "-" + url.lastPathComponent)
        try FileManager.default.moveItem(at: url, to: dest)
        return dest
    }
}

func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }

/// A plain-folder finder over `root`, as the app uses for your own folders.
func plainSource(_ root: URL) -> GenericFileSource { GenericFileSource(tool: testTool(), roots: [root]) }

/// A finder that misbehaves by asking to delete a file outside its folders.
struct RogueSource: ModelSource {
    let inner: GenericFileSource
    let outsideFile: URL
    var tool: Tool { inner.tool }
    var roots: [URL] { inner.roots }
    func scan(minSize: Int64) -> [ModelItem] { inner.scan(minSize: minSize) }
    func filesToDelete(for items: [ModelItem]) -> [ModelItem.ID: [URL]] {
        Dictionary(uniqueKeysWithValues: items.map { ($0.id, [$0.primaryPath, outsideFile]) })
    }
}

@Suite struct DeleterTests {
    @Test func permanentDeleteRemovesWhatTheFinderPlanned() throws {
        let root = try makeTempDir()
        let f = root.appendingPathComponent("m.gguf")
        try writeFile(f, bytes: 10)
        let source = plainSource(root)
        let results = Deleter.delete(source.scan(minSize: 0), using: [source], mode: .permanent, trash: try fakeTrash())
        #expect(results.first?.error == nil)
        #expect(!exists(f))
        #expect(results.first?.trashed.isEmpty == true)
    }

    @Test func trashThenRestorePutsFilesBack() throws {
        let root = try makeTempDir()
        let dir = root.appendingPathComponent("model")
        try writeFile(dir.appendingPathComponent("w.safetensors"), bytes: 10)
        let source = plainSource(root)
        let results = Deleter.delete(source.scan(minSize: 0), using: [source], mode: .trash, trash: try fakeTrash())
        #expect(!exists(dir))
        #expect(results.first?.trashed.count == 1)
        #expect(Deleter.restore(results).isEmpty)
        #expect(exists(dir.appendingPathComponent("w.safetensors")))
    }

    @Test func ollamaSharedBlobKept() throws {
        let root = try makeTempDir()
        let a = try writeOllamaModel(root, model: "a", tag: "1", layers: ["shared": 10, "ua": 10])
        let b = try writeOllamaModel(root, model: "b", tag: "1", layers: ["shared": 10, "ub": 10])
        let source = OllamaSource(root: root)
        let item = try #require(source.scan(minSize: 0).first { $0.name == "a:1" })
        _ = Deleter.delete([item], using: [source], mode: .permanent, trash: try fakeTrash())
        #expect(!exists(a))
        #expect(!exists(ollamaBlob(root, "ua")))
        #expect(exists(ollamaBlob(root, "shared")))
        #expect(exists(b))
    }

    @Test func ollamaBothDeletedRemovesShared() throws {
        let root = try makeTempDir()
        try writeOllamaModel(root, model: "a", tag: "1", layers: ["shared": 10, "ua": 10])
        try writeOllamaModel(root, model: "b", tag: "1", layers: ["shared": 10, "ub": 10])
        let source = OllamaSource(root: root)
        let results = Deleter.delete(source.scan(minSize: 0), using: [source], mode: .permanent, trash: try fakeTrash())
        #expect(results.allSatisfy { $0.error == nil })
        #expect(!exists(ollamaBlob(root, "shared")))
    }

    @Test func ollamaTrashAndRestore() throws {
        let root = try makeTempDir()
        try writeOllamaModel(root, model: "a", tag: "1", layers: ["ua": 10])
        let source = OllamaSource(root: root)
        let results = Deleter.delete(source.scan(minSize: 0), using: [source], mode: .trash, trash: try fakeTrash())
        #expect(source.scan(minSize: 0).isEmpty)
        #expect(Deleter.restore(results).isEmpty)
        #expect(source.scan(minSize: 0).map(\.name) == ["a:1"])
    }

    @Test func missingItemReportedOthersContinue() throws {
        let root = try makeTempDir()
        let gone = root.appendingPathComponent("gone.gguf")
        let here = root.appendingPathComponent("here.gguf")
        try writeFile(gone, bytes: 10)
        try writeFile(here, bytes: 10)
        let source = plainSource(root)
        let items = source.scan(minSize: 0).sorted { $0.name < $1.name }
        try FileManager.default.removeItem(at: gone)
        let results = Deleter.delete(items, using: [source], mode: .permanent, trash: try fakeTrash())
        #expect(results[0].error != nil)
        #expect(results[1].error == nil)
        #expect(!exists(here))
    }

    @Test func modelNoFinderClaimsIsNeverDeleted() throws {
        let root = try makeTempDir()
        let f = root.appendingPathComponent("m.gguf")
        try writeFile(f, bytes: 10)
        let items = plainSource(root).scan(minSize: 0)
        let unrelated = plainSource(try makeTempDir())
        let results = Deleter.delete(items, using: [unrelated], mode: .permanent, trash: try fakeTrash())
        #expect(results.first?.error != nil)
        #expect(exists(f))
    }

    @Test func fileOutsideTheFindersFoldersIsNeverDeleted() throws {
        let root = try makeTempDir()
        try writeFile(root.appendingPathComponent("m.gguf"), bytes: 10)
        let outside = try makeTempDir().appendingPathComponent("precious.txt")
        try writeFile(outside, bytes: 10)
        let rogue = RogueSource(inner: plainSource(root), outsideFile: outside)
        _ = Deleter.delete(rogue.scan(minSize: 0), using: [rogue], mode: .permanent, trash: try fakeTrash())
        #expect(exists(outside))
    }
}
