import Foundation
import Testing
@testable import ModelCleanupCore

@Suite struct GenericFileSourceTests {
    func source(_ root: URL, depth: Int? = nil) -> GenericFileSource {
        GenericFileSource(id: "test", displayName: "Test", roots: [root], groupDepth: depth)
    }

    @Test func singleFilesAtRootAreSeparateItems() throws {
        let root = try makeTempDir()
        try writeFile(root.appendingPathComponent("a.gguf"), bytes: 2 * MB)
        try writeFile(root.appendingPathComponent("b.gguf"), bytes: 3 * MB)
        let items = source(root).scan(minSize: Int64(MB))
        #expect(Set(items.map(\.name)) == ["a", "b"])
        #expect(items.allSatisfy { $0.format == .gguf })
    }

    @Test func filesInSubdirGroupedAsOneModel() throws {
        let root = try makeTempDir()
        let dir = root.appendingPathComponent("llama")
        try writeFile(dir.appendingPathComponent("part1.safetensors"), bytes: 2 * MB)
        try writeFile(dir.appendingPathComponent("part2.safetensors"), bytes: 2 * MB)
        try writeFile(dir.appendingPathComponent("config.json"), bytes: 10)
        let items = source(root).scan(minSize: Int64(MB))
        #expect(items.count == 1)
        #expect(items.first?.name == "llama")
        #expect(items.first?.format == .safetensors)
        #expect((items.first?.sizeBytes ?? 0) >= Int64(4 * MB))
        #expect(items.first?.deletion == .paths([dir]))
        #expect(items.first?.lastUsed != nil)
    }

    @Test func lmStudioDepthGrouping() throws {
        let root = try makeTempDir()
        let model = root.appendingPathComponent("pub/model-GGUF")
        try writeFile(model.appendingPathComponent("x.gguf"), bytes: 2 * MB)
        let items = source(root, depth: 2).scan(minSize: Int64(MB))
        #expect(items.count == 1)
        #expect(items.first?.name == "model-GGUF")
        #expect(items.first?.primaryPath == model)
    }

    @Test func mlxDirectoryDetected() throws {
        let root = try makeTempDir()
        let dir = root.appendingPathComponent("Qwen3-4B-mlx-4bit")
        try writeFile(dir.appendingPathComponent("model.safetensors"), bytes: 2 * MB)
        try writeFile(dir.appendingPathComponent("config.json"), bytes: 10)
        #expect(source(root).scan(minSize: Int64(MB)).first?.format == .mlx)
    }

    @Test func belowMinSizeIgnored() throws {
        let root = try makeTempDir()
        try writeFile(root.appendingPathComponent("a.gguf"), bytes: MB)
        #expect(source(root).scan(minSize: Int64(2 * MB)).isEmpty)
    }

    @Test func nonModelFilesIgnored() throws {
        let root = try makeTempDir()
        try writeFile(root.appendingPathComponent("notes.txt"), bytes: 5 * MB)
        #expect(source(root).scan(minSize: Int64(MB)).isEmpty)
    }

    @Test func unreadableDirSkipped() throws {
        let root = try makeTempDir()
        try writeFile(root.appendingPathComponent("ok/m.gguf"), bytes: 2 * MB)
        let locked = root.appendingPathComponent("locked")
        try writeFile(locked.appendingPathComponent("m.gguf"), bytes: 2 * MB)
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: locked.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked.path) }
        let items = source(root).scan(minSize: Int64(MB))
        #expect(items.map(\.name) == ["ok"])
    }

    @Test func excludedSubtreesSkipped() throws {
        let root = try makeTempDir()
        try writeFile(root.appendingPathComponent("keep/m.gguf"), bytes: 2 * MB)
        try writeFile(root.appendingPathComponent("skip/m.gguf"), bytes: 2 * MB)
        let src = GenericFileSource(id: "c", displayName: "C", roots: [root],
                                    excluding: [root.appendingPathComponent("skip")])
        #expect(src.scan(minSize: Int64(MB)).map(\.name) == ["keep"])
    }

    @Test func legacyGGMLDetected() throws {
        let root = try makeTempDir()
        try writeFile(root.appendingPathComponent("m-GGML/llama.ggmlv3.q4_0.bin"), bytes: 2 * MB)
        let item = source(root).scan(minSize: Int64(MB)).first
        #expect(item?.format == .ggml)
        #expect(item?.note?.contains("Legacy") == true)
    }
}
