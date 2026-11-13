import Foundation
import Testing
@testable import WeightlessCore

/// Where each tool looks, including folders set by environment variables and tool settings.
@Suite struct ToolFolderTests {
    func finders(home: URL, env: [String: String] = [:]) -> [any ModelFinder] {
        ToolCatalog.builtInFinders(in: ToolEnvironment(home: home, variables: env))
    }

    func makeHFModel(_ hub: URL, _ name: String, bytes: Int) throws {
        try writeFile(hub.appendingPathComponent("models--\(name)/blobs/x"), bytes: bytes)
    }

    @Test func envOverridesRespected() throws {
        let home = try makeTempDir()
        let hub = home.appendingPathComponent("custom/hf")
        try makeHFModel(hub, "a--b", bytes: MB)
        let hf = finders(home: home, env: ["HF_HUB_CACHE": hub.path]).first { $0.tool == .huggingFace }
        #expect(hf?.roots == [hub.canonical])
    }

    @Test func hfHomeUsedWhenNoHubCache() throws {
        let home = try makeTempDir()
        let hub = home.appendingPathComponent("hfhome/hub")
        try makeHFModel(hub, "a--b", bytes: MB)
        let hf = finders(home: home, env: ["HF_HOME": home.appendingPathComponent("hfhome").path])
            .first { $0.tool == .huggingFace }
        #expect(hf?.roots == [hub.canonical])
    }

    @Test func variableLookupDecidesOllamaFolder() throws {
        let home = try makeTempDir()
        let models = home.appendingPathComponent("ext/ollama")
        try writeOllamaModel(models, model: "m", tag: "1", layers: ["a": MB])
        let env = ToolEnvironment(home: home, variable: { $0 == "OLLAMA_MODELS" ? models.path : nil })
        let srcs = ToolCatalog.builtInFinders(in: env)
        #expect(srcs.first { $0.tool == .ollama }?.roots == [models.canonical])
    }

    @Test func lmStudioSettingsFolderIncluded() throws {
        let home = try makeTempDir()
        let custom = home.appendingPathComponent("Models/LMS")
        try FileManager.default.createDirectory(at: custom, withIntermediateDirectories: true)
        try writeFile(home.appendingPathComponent(".lmstudio/settings.json"), bytes: 0)
        try Data(#"{"downloadsFolder":"\#(custom.path)"}"#.utf8)
            .write(to: home.appendingPathComponent(".lmstudio/settings.json"))
        let lms = finders(home: home).first { $0.tool == .lmStudio }
        #expect(lms?.roots.contains(custom.canonical) == true)
    }

    @Test func onlyExistingFoldersAreKept() throws {
        let base = try makeTempDir()
        let outer = base.appendingPathComponent("outer")
        try FileManager.default.createDirectory(at: outer.appendingPathComponent("inner"), withIntermediateDirectories: true)
        let folders = existingFolders([outer.appendingPathComponent("inner"), outer, outer,
                                       base.appendingPathComponent("missing")])
        #expect(folders == [outer.canonical])
    }
}
