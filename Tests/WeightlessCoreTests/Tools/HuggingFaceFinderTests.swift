import Foundation
import Testing
@testable import WeightlessCore

@Suite struct HuggingFaceFinderTests {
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
        let source = HuggingFaceFinder(root: root)
        let items = source.scan()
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
        #expect(HuggingFaceFinder(root: root).scan().isEmpty)
    }

    @Test func mlxDetected() throws {
        let root = try makeTempDir()
        try makeRepo(root, "models--mlx-community--Foo-4bit", file: "model.safetensors", bytes: 2 * MB)
        #expect(HuggingFaceFinder(root: root).scan().first?.format == .mlx)
    }

    @Test func locksDeletedWithRepo() throws {
        let root = try makeTempDir()
        try makeRepo(root, "models--a--b", file: "m.gguf", bytes: 2 * MB)
        let lock = root.appendingPathComponent(".locks/models--a--b")
        try FileManager.default.createDirectory(at: lock, withIntermediateDirectories: true)
        let source = HuggingFaceFinder(root: root)
        let item = try #require(source.scan().first)
        #expect(plannedFiles(source, item) == ([root.appendingPathComponent("models--a--b").canonical, lock.canonical]))
    }
}

@Suite struct HuggingFaceWebPageTests {
    @Test func repoLinksToItsHuggingFacePage() throws {
        let root = try makeTempDir()
        try writeFile(root.appendingPathComponent("models--mlx-community--Qwen3-8B-4bit/blobs/x"), bytes: 2 * MB)
        let item = try #require(HuggingFaceFinder(root: root).scan().first)
        #expect(item.webPage == WebPage(site: .huggingFace,
                                        url: URL(string: "https://huggingface.co/mlx-community/Qwen3-8B-4bit")!))
    }
}

/// Newer huggingface_hub keeps file data in one shared `<hub>/blobs/` store, and each model's
/// own `blobs/` folder only holds links into it.
@Suite struct HuggingFaceSharedStoreTests {
    /// Builds a model whose blob is a link into the shared store.
    func makeLinkedRepo(_ hub: URL, _ dirName: String, sharedBlob: String, bytes: Int) throws -> URL {
        let shared = hub.appendingPathComponent("blobs/ab/\(sharedBlob)")
        if !FileManager.default.fileExists(atPath: shared.path) { try writeFile(shared, bytes: bytes) }
        let repo = hub.appendingPathComponent(dirName)
        let link = repo.appendingPathComponent("blobs/\(sharedBlob)")
        try FileManager.default.createDirectory(at: link.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: shared)
        let snap = repo.appendingPathComponent("snapshots/rev1")
        try FileManager.default.createDirectory(at: snap, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(atPath: snap.appendingPathComponent("\(sharedBlob).gguf").path,
                                                   withDestinationPath: "../../blobs/\(sharedBlob)")
        return shared
    }

    @Test func sizeCountsTheSharedStoreFiles() throws {
        let hub = try makeTempDir()
        _ = try makeLinkedRepo(hub, "models--a--b", sharedBlob: "x1", bytes: 3 * MB)
        let item = try #require(HuggingFaceFinder(root: hub).scan().first)
        #expect(item.sizeBytes >= Int64(3 * MB))
    }

    @Test func sharedStoreFolderIsNotAModel() throws {
        let hub = try makeTempDir()
        _ = try makeLinkedRepo(hub, "models--a--b", sharedBlob: "x1", bytes: 3 * MB)
        #expect(HuggingFaceFinder(root: hub).scan().map(\.name) == ["a/b"])
    }

    @Test func deletingRemovesStoreFilesOnlyThatModelUses() throws {
        let hub = try makeTempDir()
        let own = try makeLinkedRepo(hub, "models--a--b", sharedBlob: "own", bytes: 10)
        let both = try makeLinkedRepo(hub, "models--a--b", sharedBlob: "both", bytes: 10)
        _ = try makeLinkedRepo(hub, "models--c--d", sharedBlob: "both", bytes: 10)
        let finder = HuggingFaceFinder(root: hub)
        let item = finder.scan().first { $0.name == "a/b" }
        let files = Set(plannedFiles(finder, item) ?? [])
        #expect(files.contains(own.canonical))
        #expect(!files.contains(both.canonical))
    }
}

@Suite struct FinderClaimTests {
    @Test func hubFinderOnlyClaimsHubModels() throws {
        let root = try makeTempDir()
        try writeFile(root.appendingPathComponent("loose.gguf"), bytes: 2 * MB)
        try writeFile(root.appendingPathComponent("models--a--b/blobs/x"), bytes: 2 * MB)
        let plain = PlainFolderFinder(tool: .llamaCpp, roots: [root], excluding: [root.appendingPathComponent("models--a--b")])
        let hub = HuggingFaceFinder(tool: .llamaCpp, root: root)
        let loose = try #require(plain.scan().first)
        let repo = try #require(hub.scan().first)
        #expect(plain.claims(loose) && !plain.claims(repo))
        #expect(hub.claims(repo) && !hub.claims(loose))
    }
}
