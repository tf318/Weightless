import Foundation
import Testing
@testable import WeightlessCore

@Suite struct HuggingFaceHubSourceTests {
    /// Builds a hub-cache repo: blob file plus a snapshot symlink pointing at it.
    func makeRepo(_ root: URL, _ dirName: String, file: String, bytes: Int) throws {
        let repo = root.appendingPathComponent(dirName)
        try writeFile(repo.appendingPathComponent("blobs/abc123"), bytes: bytes)
        let snap = repo.appendingPathComponent("snapshots/rev1")
        try FileManager.default.createDirectory(at: snap, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(
            atPath: snap.appendingPathComponent(file).path, withDestinationPath: "../../blobs/abc123")
    }

    @Test func oneItemPerRepo() throws {
        let root = try makeTempDir()
        try makeRepo(root, "models--Qwen--Qwen3-8B-GGUF", file: "q.gguf", bytes: 3 * MB)
        let source = HuggingFaceHubSource(root: root)
        let items = source.scan(minSize: Int64(MB))
        #expect(items.count == 1)
        #expect(items.first?.name == "Qwen/Qwen3-8B-GGUF")
        #expect(items.first?.format == .gguf)
        let size = items.first?.sizeBytes ?? 0
        #expect(size >= Int64(3 * MB) && size < Int64(3 * MB + 200_000))
        #expect(plannedFiles(source, items.first) == ([root.appendingPathComponent("models--Qwen--Qwen3-8B-GGUF").canonical]))
    }

    @Test func datasetsIgnored() throws {
        let root = try makeTempDir()
        try makeRepo(root, "datasets--x--y", file: "d.bin", bytes: 5 * MB)
        #expect(HuggingFaceHubSource(root: root).scan(minSize: Int64(MB)).isEmpty)
    }

    @Test func mlxDetected() throws {
        let root = try makeTempDir()
        try makeRepo(root, "models--mlx-community--Foo-4bit", file: "model.safetensors", bytes: 2 * MB)
        #expect(HuggingFaceHubSource(root: root).scan(minSize: Int64(MB)).first?.format == .mlx)
    }

    @Test func locksDeletedWithRepo() throws {
        let root = try makeTempDir()
        try makeRepo(root, "models--a--b", file: "m.gguf", bytes: 2 * MB)
        let lock = root.appendingPathComponent(".locks/models--a--b")
        try FileManager.default.createDirectory(at: lock, withIntermediateDirectories: true)
        let source = HuggingFaceHubSource(root: root)
        let item = try #require(source.scan(minSize: Int64(MB)).first)
        #expect(plannedFiles(source, item) == ([root.appendingPathComponent("models--a--b").canonical, lock.canonical]))
    }
}

@Suite struct HuggingFaceWebPageTests {
    @Test func repoLinksToItsHuggingFacePage() throws {
        let root = try makeTempDir()
        try writeFile(root.appendingPathComponent("models--mlx-community--Qwen3-8B-4bit/blobs/x"), bytes: 2 * MB)
        let item = try #require(HuggingFaceHubSource(root: root).scan(minSize: 0).first)
        #expect(item.webPage == WebPage(site: .huggingFace,
                                        url: URL(string: "https://huggingface.co/mlx-community/Qwen3-8B-4bit")!))
    }
}
