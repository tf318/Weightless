import Foundation
import Testing
@testable import ModelCleanupCore

@Suite struct OllamaSourceTests {
    @Test func listsModelsWithTags() throws {
        let root = try makeTempDir()
        try writeOllamaModel(root, model: "llama3", tag: "8b", layers: ["aa": 2 * MB])
        try writeOllamaModel(root, namespace: "someone", model: "coder", tag: "latest", layers: ["bb": 2 * MB])
        let names = Set(OllamaSource(root: root).scan(minSize: Int64(MB)).map(\.name))
        #expect(names == ["llama3:8b", "someone/coder:latest"])
    }

    @Test func sharedBlobsNotCountedInSize() throws {
        let root = try makeTempDir()
        try writeOllamaModel(root, model: "a", tag: "1", layers: ["shared": 3 * MB, "ua": 2 * MB])
        try writeOllamaModel(root, model: "b", tag: "1", layers: ["shared": 3 * MB, "ub": 2 * MB])
        let items = OllamaSource(root: root).scan(minSize: Int64(MB))
        #expect(items.count == 2)
        for item in items {
            #expect(item.sizeBytes >= Int64(2 * MB) && item.sizeBytes < Int64(2 * MB + 200_000))
            #expect(item.note?.contains("shared") == true)
            #expect(item.format == .ollama)
        }
    }

    @Test func blobsToRemoveKeepsSharedBlob() throws {
        let root = try makeTempDir()
        let a = try writeOllamaModel(root, model: "a", tag: "1", layers: ["shared": MB, "ua": MB])
        try writeOllamaModel(root, model: "b", tag: "1", layers: ["shared": MB, "ub": MB])
        let blobs = OllamaSource(root: root).blobsToRemove(deleting: [a.canonical])
        #expect(blobs.map(\.lastPathComponent) == ["sha256-ua"])
    }

    @Test func malformedManifestSkipped() throws {
        let root = try makeTempDir()
        try writeOllamaModel(root, model: "good", tag: "1", layers: ["g": 2 * MB])
        let bad = root.appendingPathComponent("manifests/registry.ollama.ai/library/bad/1")
        try FileManager.default.createDirectory(at: bad.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: bad)
        #expect(OllamaSource(root: root).scan(minSize: Int64(MB)).map(\.name) == ["good:1"])
    }
}
