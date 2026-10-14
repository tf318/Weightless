import Foundation
import Testing
@testable import ModelCleanupCore

/// Moves files into a temp folder instead of the user's real Trash.
func fakeTrash() throws -> Deleter.Trasher {
    let bin = try makeTempDir()
    return { url in
        let dest = bin.appendingPathComponent(UUID().uuidString + "-" + url.lastPathComponent)
        try FileManager.default.moveItem(at: url, to: dest)
        return dest
    }
}

func pathItem(_ url: URL) -> ModelItem {
    ModelItem(name: url.lastPathComponent, sourceID: "custom", sourceName: "Custom", format: .gguf,
              sizeBytes: 1, modified: nil, lastUsed: nil, primaryPath: url, deletion: .paths([url]))
}

func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }

@Suite struct DeleterTests {
    @Test func permanentDeleteRemovesPaths() throws {
        let root = try makeTempDir()
        let f = root.appendingPathComponent("m.gguf")
        try writeFile(f, bytes: 10)
        let results = Deleter.delete([pathItem(f)], mode: .permanent, ollamaCLI: nil, trash: try fakeTrash())
        #expect(results.first?.error == nil)
        #expect(!exists(f))
        #expect(results.first?.trashed.isEmpty == true)
    }

    @Test func trashThenRestorePutsFilesBack() throws {
        let root = try makeTempDir()
        let dir = root.appendingPathComponent("model")
        try writeFile(dir.appendingPathComponent("w.safetensors"), bytes: 10)
        let results = Deleter.delete([pathItem(dir)], mode: .trash, ollamaCLI: nil, trash: try fakeTrash())
        #expect(!exists(dir))
        #expect(results.first?.trashed.count == 1)
        #expect(Deleter.restore(results).isEmpty)
        #expect(exists(dir.appendingPathComponent("w.safetensors")))
    }

    @Test func ollamaSharedBlobKept() throws {
        let root = try makeTempDir()
        let a = try writeOllamaModel(root, model: "a", tag: "1", layers: ["shared": 10, "ua": 10])
        let b = try writeOllamaModel(root, model: "b", tag: "1", layers: ["shared": 10, "ub": 10])
        let item = try #require(OllamaSource(root: root).scan(minSize: 0).first { $0.name == "a:1" })
        _ = Deleter.delete([item], mode: .permanent, ollamaCLI: nil, trash: try fakeTrash())
        #expect(!exists(a))
        #expect(!exists(root.appendingPathComponent("blobs/sha256-ua")))
        #expect(exists(root.appendingPathComponent("blobs/sha256-shared")))
        #expect(exists(b))
    }

    @Test func ollamaBothDeletedRemovesShared() throws {
        let root = try makeTempDir()
        try writeOllamaModel(root, model: "a", tag: "1", layers: ["shared": 10, "ua": 10])
        try writeOllamaModel(root, model: "b", tag: "1", layers: ["shared": 10, "ub": 10])
        let items = OllamaSource(root: root).scan(minSize: 0)
        let results = Deleter.delete(items, mode: .permanent, ollamaCLI: nil, trash: try fakeTrash())
        #expect(results.allSatisfy { $0.error == nil })
        #expect(!exists(root.appendingPathComponent("blobs/sha256-shared")))
    }

    @Test func ollamaTrashAndRestore() throws {
        let root = try makeTempDir()
        try writeOllamaModel(root, model: "a", tag: "1", layers: ["ua": 10])
        let items = OllamaSource(root: root).scan(minSize: 0)
        let results = Deleter.delete(items, mode: .trash, ollamaCLI: nil, trash: try fakeTrash())
        #expect(OllamaSource(root: root).scan(minSize: 0).isEmpty)
        #expect(Deleter.restore(results).isEmpty)
        #expect(OllamaSource(root: root).scan(minSize: 0).map(\.name) == ["a:1"])
    }

    @Test func missingItemReportedOthersContinue() throws {
        let root = try makeTempDir()
        let gone = root.appendingPathComponent("gone.gguf")
        let here = root.appendingPathComponent("here.gguf")
        try writeFile(here, bytes: 10)
        let results = Deleter.delete([pathItem(gone), pathItem(here)], mode: .permanent,
                                     ollamaCLI: nil, trash: try fakeTrash())
        #expect(results[0].error != nil)
        #expect(results[1].error == nil)
        #expect(!exists(here))
    }
}
