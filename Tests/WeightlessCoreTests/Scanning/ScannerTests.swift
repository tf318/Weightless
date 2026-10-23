import Foundation
import Testing
@testable import WeightlessCore

@Suite struct ScannerTests {
    func sources(home: URL, env: [String: String] = [:]) -> [any ModelSource] {
        ToolCatalog.builtInSources(in: ToolEnvironment(home: home, variables: env))
    }

    func makeHFModel(_ hub: URL, _ name: String, bytes: Int) throws {
        try writeFile(hub.appendingPathComponent("models--\(name)/blobs/x"), bytes: bytes)
    }

    @Test func envOverridesRespected() throws {
        let home = try makeTempDir()
        let hub = home.appendingPathComponent("custom/hf")
        try makeHFModel(hub, "a--b", bytes: MB)
        let hf = sources(home: home, env: ["HF_HUB_CACHE": hub.path]).first { $0.tool.id == "huggingface" }
        #expect(hf?.roots == [hub.canonical])
    }

    @Test func hfHomeUsedWhenNoHubCache() throws {
        let home = try makeTempDir()
        let hub = home.appendingPathComponent("hfhome/hub")
        try makeHFModel(hub, "a--b", bytes: MB)
        let hf = sources(home: home, env: ["HF_HOME": home.appendingPathComponent("hfhome").path])
            .first { $0.tool.id == "huggingface" }
        #expect(hf?.roots == [hub.canonical])
    }

    @Test func variableLookupDecidesOllamaFolder() throws {
        let home = try makeTempDir()
        let models = home.appendingPathComponent("ext/ollama")
        try writeOllamaModel(models, model: "m", tag: "1", layers: ["a": MB])
        let env = ToolEnvironment(home: home, variable: { $0 == "OLLAMA_MODELS" ? models.path : nil })
        let srcs = ToolCatalog.builtInSources(in: env)
        #expect(srcs.first { $0.tool.id == "ollama" }?.roots == [models.canonical])
    }

    @Test func lmStudioSettingsFolderIncluded() throws {
        let home = try makeTempDir()
        let custom = home.appendingPathComponent("Models/LMS")
        try FileManager.default.createDirectory(at: custom, withIntermediateDirectories: true)
        try writeFile(home.appendingPathComponent(".lmstudio/settings.json"), bytes: 0)
        try Data(#"{"downloadsFolder":"\#(custom.path)"}"#.utf8)
            .write(to: home.appendingPathComponent(".lmstudio/settings.json"))
        let lms = sources(home: home).first { $0.tool.id == "lmstudio" }
        #expect(lms?.roots.contains(custom.canonical) == true)
    }

    @Test func missingRootsOmitted() throws {
        #expect(sources(home: try makeTempDir()).isEmpty)
    }

    @Test func overlappingCustomFolderNoDuplicates() async throws {
        let home = try makeTempDir()
        try makeHFModel(home.appendingPathComponent(".cache/huggingface/hub"), "org--m", bytes: 3 * MB)
        let builtIn = sources(home: home)
        let custom = ToolCatalog.userFolders([home.appendingPathComponent(".cache")],
                                                 excluding: builtIn.flatMap(\.roots))
        let items = await Scanner.scan(sources: builtIn + [custom], minSize: Int64(MB))
        #expect(items.map(\.tool) == [.huggingFace])
    }

    @Test func nestedCustomFoldersDeduped() async throws {
        let root = try makeTempDir()
        try writeFile(root.appendingPathComponent("a/m/x.gguf"), bytes: 2 * MB)
        let custom = ToolCatalog.userFolders(
            [root, root.appendingPathComponent("a")], excluding: [])
        let items = await Scanner.scan(sources: [custom], minSize: Int64(MB))
        #expect(items.count == 1)
    }

    @Test func resultsSortedBySizeDesc() async throws {
        let root = try makeTempDir()
        try writeFile(root.appendingPathComponent("small.gguf"), bytes: 2 * MB)
        try writeFile(root.appendingPathComponent("big.gguf"), bytes: 4 * MB)
        let items = await Scanner.scan(sources: [ToolCatalog.userFolders([root], excluding: [])],
                                       minSize: Int64(MB))
        #expect(items.map(\.name) == ["big", "small"])
    }
}
