import Foundation
import Testing
@testable import WeightlessCore

@Suite struct ScannerTests {
    func sources(home: URL, env: [String: String] = [:]) -> [any ModelFinder] {
        ToolCatalog.builtInFinders(in: ToolEnvironment(home: home, variables: env))
    }

    func makeHFModel(_ hub: URL, _ name: String, bytes: Int) throws {
        try writeFile(hub.appendingPathComponent("models--\(name)/blobs/x"), bytes: bytes)
    }

    @Test func missingRootsOmitted() throws {
        #expect(sources(home: try makeTempDir()).isEmpty)
    }

    @Test func modelsBelowTheSizeLimitAreLeftOut() async throws {
        let root = try makeTempDir()
        try writeFile(root.appendingPathComponent("small.gguf"), bytes: MB)
        try writeFile(root.appendingPathComponent("big.gguf"), bytes: 3 * MB)
        let items = await Scanner.scan(finders: [PlainFolderFinder(tool: testTool(), roots: [root])],
                                       minSize: Int64(2 * MB))
        #expect(items.map(\.name) == ["big"])
    }

    @Test func overlappingCustomFolderNoDuplicates() async throws {
        let home = try makeTempDir()
        try makeHFModel(home.appendingPathComponent(".cache/huggingface/hub"), "org--m", bytes: 3 * MB)
        let builtIn = sources(home: home)
        let custom = PlainFolderFinder.userFolders([home.appendingPathComponent(".cache")],
                                                 excluding: builtIn.flatMap(\.roots))
        let items = await Scanner.scan(finders: builtIn + [custom], minSize: Int64(MB))
        #expect(items.map(\.tool) == [.huggingFace])
    }

    @Test func nestedCustomFoldersDeduped() async throws {
        let root = try makeTempDir()
        try writeFile(root.appendingPathComponent("a/m/x.gguf"), bytes: 2 * MB)
        let custom = PlainFolderFinder.userFolders(
            [root, root.appendingPathComponent("a")], excluding: [])
        let items = await Scanner.scan(finders: [custom], minSize: Int64(MB))
        #expect(items.count == 1)
    }

    @Test func resultsSortedBySizeDesc() async throws {
        let root = try makeTempDir()
        try writeFile(root.appendingPathComponent("small.gguf"), bytes: 2 * MB)
        try writeFile(root.appendingPathComponent("big.gguf"), bytes: 4 * MB)
        let items = await Scanner.scan(finders: [PlainFolderFinder.userFolders([root], excluding: [])],
                                       minSize: Int64(MB))
        #expect(items.map(\.name) == ["big", "small"])
    }
}
