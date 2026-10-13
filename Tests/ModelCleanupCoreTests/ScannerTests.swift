import Foundation
import Testing
@testable import ModelCleanupCore

@Suite struct ScannerTests {
    func sources(home: URL, env: [String: String] = [:]) -> [any ModelSource] {
        SourceRegistry.builtInSources(home: home, env: env, launchctlEnv: { _ in nil })
    }

    func makeHFModel(_ hub: URL, _ name: String, bytes: Int) throws {
        try writeFile(hub.appendingPathComponent("models--\(name)/blobs/x"), bytes: bytes)
    }

    @Test func envOverridesRespected() throws {
        let home = try makeTempDir()
        let hub = home.appendingPathComponent("custom/hf")
        try makeHFModel(hub, "a--b", bytes: MB)
        let hf = sources(home: home, env: ["HF_HUB_CACHE": hub.path]).first { $0.id == "huggingface" }
        #expect(hf?.roots == [hub.canonical])
    }

    @Test func hfHomeUsedWhenNoHubCache() throws {
        let home = try makeTempDir()
        let hub = home.appendingPathComponent("hfhome/hub")
        try makeHFModel(hub, "a--b", bytes: MB)
        let hf = sources(home: home, env: ["HF_HOME": home.appendingPathComponent("hfhome").path])
            .first { $0.id == "huggingface" }
        #expect(hf?.roots == [hub.canonical])
    }

    @Test func launchctlEnvUsedWhenProcessEnvMissing() throws {
        let home = try makeTempDir()
        let models = home.appendingPathComponent("ext/ollama")
        try writeOllamaModel(models, model: "m", tag: "1", layers: ["a": MB])
        let srcs = SourceRegistry.builtInSources(home: home, env: [:],
                                                 launchctlEnv: { $0 == "OLLAMA_MODELS" ? models.path : nil })
        #expect(srcs.first { $0.id == "ollama" }?.roots == [models.canonical])
    }

    @Test func lmStudioSettingsFolderIncluded() throws {
        let home = try makeTempDir()
        let custom = home.appendingPathComponent("Models/LMS")
        try FileManager.default.createDirectory(at: custom, withIntermediateDirectories: true)
        try writeFile(home.appendingPathComponent(".lmstudio/settings.json"), bytes: 0)
        try Data(#"{"downloadsFolder":"\#(custom.path)"}"#.utf8)
            .write(to: home.appendingPathComponent(".lmstudio/settings.json"))
        let lms = sources(home: home).first { $0.id == "lmstudio" }
        #expect(lms?.roots.contains(custom.canonical) == true)
    }

    @Test func missingRootsOmitted() throws {
        #expect(sources(home: try makeTempDir()).isEmpty)
    }

    @Test func overlappingCustomFolderNoDuplicates() async throws {
        let home = try makeTempDir()
        try makeHFModel(home.appendingPathComponent(".cache/huggingface/hub"), "org--m", bytes: 3 * MB)
        let builtIn = sources(home: home)
        let custom = SourceRegistry.customSource(folders: [home.appendingPathComponent(".cache")],
                                                 excluding: builtIn.flatMap(\.roots))
        let items = await Scanner.scan(sources: builtIn + [custom], minSize: Int64(MB))
        #expect(items.map(\.sourceID) == ["huggingface"])
    }

    @Test func nestedCustomFoldersDeduped() async throws {
        let root = try makeTempDir()
        try writeFile(root.appendingPathComponent("a/m/x.gguf"), bytes: 2 * MB)
        let custom = SourceRegistry.customSource(
            folders: [root, root.appendingPathComponent("a")], excluding: [])
        let items = await Scanner.scan(sources: [custom], minSize: Int64(MB))
        #expect(items.count == 1)
    }

    @Test func resultsSortedBySizeDesc() async throws {
        let root = try makeTempDir()
        try writeFile(root.appendingPathComponent("small.gguf"), bytes: 2 * MB)
        try writeFile(root.appendingPathComponent("big.gguf"), bytes: 4 * MB)
        let items = await Scanner.scan(sources: [SourceRegistry.customSource(folders: [root], excluding: [])],
                                       minSize: Int64(MB))
        #expect(items.map(\.name) == ["big", "small"])
    }
}
