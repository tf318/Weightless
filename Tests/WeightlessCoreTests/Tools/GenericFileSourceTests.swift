import Foundation
import Testing
@testable import WeightlessCore

@Suite struct GenericFileSourceTests {
    func source(_ root: URL, depth: Int? = nil) -> GenericFileSource {
        GenericFileSource(tool: testTool(), roots: [root], groupDepth: depth)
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
        #expect(plannedFiles(source(root), items.first) == [dir])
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
        let src = GenericFileSource(tool: testTool(isUserFolder: true), roots: [root],
                                    excluding: [root.appendingPathComponent("skip")])
        #expect(src.scan(minSize: Int64(MB)).map(\.name) == ["keep"])
    }

    @Test func legacyGGMLDetected() throws {
        let root = try makeTempDir()
        try writeFile(root.appendingPathComponent("m-GGML/llama.ggmlv3.q4_0.bin"), bytes: 2 * MB)
        let item = source(root).scan(minSize: Int64(MB)).first
        #expect(item?.format == .ggml)
        #expect(item?.notes == ["GGML format, replaced by GGUF in 2023"])
    }
}

@Suite struct GenericFileSourceSafetyTests {
    @Test func fileAtGroupDepthIsItsOwnItemDeterministically() async throws {
        let root = try makeTempDir()
        try writeFile(root.appendingPathComponent("pub/stray.gguf"), bytes: 2 * MB)
        try writeFile(root.appendingPathComponent("pub/ModelA/a.gguf"), bytes: 2 * MB)
        try writeFile(root.appendingPathComponent("pub/ModelB/b.gguf"), bytes: 2 * MB)
        let src = GenericFileSource(tool: .lmStudio, roots: [root], groupDepth: 2)
        for _ in 0..<5 {
            let items = await Scanner.scan(sources: [src], minSize: Int64(MB))
            #expect(Set(items.map(\.name)) == ["stray", "ModelA", "ModelB"])
            #expect(plannedFiles(src, items.first { $0.name == "stray" })
                    == [root.appendingPathComponent("pub/stray.gguf").canonical])
        }
    }

    @Test func folderWithNonModelContentDeletesOnlyModelFiles() throws {
        let root = try makeTempDir()
        let game = root.appendingPathComponent("Game")
        try writeFile(game.appendingPathComponent("data.bin"), bytes: 2 * MB)
        try writeFile(game.appendingPathComponent("savegames/slot1.dat"), bytes: 5 * MB)
        let src = GenericFileSource(tool: .userFolders, roots: [root])
        let items = src.scan(minSize: Int64(MB))
        #expect(items.count == 1)
        #expect(plannedFiles(src, items.first) == [game.appendingPathComponent("data.bin").canonical])
        #expect((items.first?.sizeBytes ?? 0) < Int64(3 * MB))
    }

    @Test func nestedCustomFoldersNeverDeleteUserFolder() async throws {
        let root = try makeTempDir()
        let sub = root.appendingPathComponent("sub")
        try writeFile(sub.appendingPathComponent("a.gguf"), bytes: 2 * MB)
        try writeFile(sub.appendingPathComponent("b.gguf"), bytes: 2 * MB)
        try writeFile(sub.appendingPathComponent("notes/photos.jpg"), bytes: 20 * MB)
        let custom = ToolCatalog.userFolders([root, sub], excluding: [])
        let items = await Scanner.scan(sources: [custom], minSize: Int64(MB))
        #expect(Set(items.map(\.name)) == ["a", "b"])
        for item in items {
            #expect(plannedFiles(custom, item)?.allSatisfy { $0.pathExtension == "gguf" } == true)
        }
    }

    @Test func groupContainingExcludedRootIsDissolved() throws {
        let root = try makeTempDir()
        let lms = root.appendingPathComponent("lm-studio")
        try writeFile(lms.appendingPathComponent("extra.gguf"), bytes: 2 * MB)
        try writeFile(lms.appendingPathComponent("models/m.gguf"), bytes: 10)
        let src = GenericFileSource(tool: .userFolders, roots: [root],
                                    excluding: [lms.appendingPathComponent("models")])
        let items = src.scan(minSize: Int64(MB))
        #expect(items.count == 1)
        #expect(plannedFiles(src, items.first) == [lms.appendingPathComponent("extra.gguf").canonical])
    }

    @Test func symlinkedRootIsScanned() throws {
        let real = try makeTempDir()
        try writeFile(real.appendingPathComponent("m.gguf"), bytes: 2 * MB)
        let link = try makeTempDir().appendingPathComponent("models")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)
        let src = ToolCatalog.userFolders([link], excluding: [])
        #expect(src.scan(minSize: Int64(MB)).map(\.name) == ["m"])
    }
}

@Suite struct GenericWebPageTests {
    @Test func plainFilesHaveNoWebPage() throws {
        let root = try makeTempDir()
        try writeFile(root.appendingPathComponent("m.gguf"), bytes: 2 * MB)
        #expect(GenericFileSource(tool: testTool(), roots: [root]).scan(minSize: 0).first?.webPage == nil)
    }
}
