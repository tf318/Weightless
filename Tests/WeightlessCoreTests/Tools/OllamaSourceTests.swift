import Foundation
import Testing
@testable import WeightlessCore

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
        #expect(blobs == [ollamaBlob(root, "ua").canonical])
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

@Suite struct OllamaSafetyTests {
    @Test func traversalDigestNeverDeletesOutsideBlobs() throws {
        let root = try makeTempDir()
        let victim = root.deletingLastPathComponent().appendingPathComponent("victim-\(UUID().uuidString).txt")
        try writeFile(victim, bytes: 10)
        defer { try? FileManager.default.removeItem(at: victim) }
        let manifest = root.appendingPathComponent("manifests/registry.ollama.ai/library/evil/1")
        try FileManager.default.createDirectory(at: manifest.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"layers":[{"digest":"../../\#(victim.lastPathComponent)"}]}"#.utf8).write(to: manifest)
        let source = OllamaSource(root: root)
        #expect(source.blobsToRemove(deleting: [manifest.canonical]).isEmpty)
        let items = source.scan(minSize: 0)
        _ = Deleter.delete(items, mode: .permanent, trash: try fakeTrash())
        #expect(FileManager.default.fileExists(atPath: victim.path))
    }
}

@Suite struct OllamaWebPageTests {
    func page(_ root: URL, _ name: String) throws -> WebPage? {
        try #require(OllamaSource(root: root).scan(minSize: 0).first { $0.name == name }).webPage
    }

    @Test func libraryModelLinksToOllamaLibrary() throws {
        let root = try makeTempDir()
        try writeOllamaModel(root, model: "llama3", tag: "8b", layers: ["a": 10])
        #expect(try page(root, "llama3:8b")?.url == URL(string: "https://ollama.com/library/llama3"))
        #expect(try page(root, "llama3:8b")?.siteName == "Ollama")
    }

    @Test func userModelLinksToItsOwnersPage() throws {
        let root = try makeTempDir()
        try writeOllamaModel(root, namespace: "someone", model: "coder", tag: "latest", layers: ["a": 10])
        #expect(try page(root, "someone/coder:latest")?.url == URL(string: "https://ollama.com/someone/coder"))
    }

    @Test func modelPulledFromHuggingFaceLinksThere() throws {
        let root = try makeTempDir()
        let manifest = root.appendingPathComponent("manifests/hf.co/bartowski/Phi-4-GGUF/Q4_K_M")
        try FileManager.default.createDirectory(at: manifest.deletingLastPathComponent(), withIntermediateDirectories: true)
        try writeFile(ollamaBlob(root, "p"), bytes: 10)
        try Data(#"{"layers":[{"digest":"sha256:\#(digestHex("p"))"}]}"#.utf8).write(to: manifest)
        let item = try #require(OllamaSource(root: root).scan(minSize: 0).first)
        #expect(item.webPage == WebPage(siteName: "Hugging Face",
                                        url: URL(string: "https://huggingface.co/bartowski/Phi-4-GGUF")!))
    }
}
