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

    // MARK: Helpers

    func folder(_ url: URL) throws -> URL {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url.canonical
    }

    func roots(_ tool: Tool, home: URL, env: [String: String] = [:]) -> Set<URL> {
        Set(finders(home: home, env: env).filter { $0.tool == tool }.flatMap(\.roots))
    }

    func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    // MARK: LM Studio

    @Test func lmStudioFollowsItsHomePointer() throws {
        let home = try makeTempDir()
        let moved = try folder(home.appendingPathComponent("Elsewhere/LMS"))
        let models = try folder(moved.appendingPathComponent("models"))
        try write(moved.path, to: home.appendingPathComponent(".lmstudio-home-pointer"))
        #expect(roots(.lmStudio, home: home).contains(models))
    }

    @Test func lmStudioReadsTheOlderHomesSettings() throws {
        let home = try makeTempDir()
        let custom = try folder(home.appendingPathComponent("Models/Old"))
        try write(#"{"downloadsFolder":"\#(custom.path)"}"#, to: home.appendingPathComponent(".cache/lm-studio/settings.json"))
        #expect(roots(.lmStudio, home: home).contains(custom))
    }

    // MARK: Jan

    @Test func janScansEveryLayoutItHasUsed() throws {
        let home = try makeTempDir()
        let data = home.appendingPathComponent("Library/Application Support/Jan/data")
        let expected: Set<URL> = [
            try folder(home.appendingPathComponent("jan/models")),
            try folder(data.appendingPathComponent("models")),
            try folder(data.appendingPathComponent("llamacpp/models")),
            try folder(data.appendingPathComponent("mlx/models")),
        ]
        #expect(roots(.jan, home: home) == expected)
    }

    @Test func janFollowsAMovedDataFolder() throws {
        let home = try makeTempDir()
        let moved = try folder(home.appendingPathComponent("Ext/JanData/llamacpp/models"))
        try write(#"{"data_folder":"\#(home.appendingPathComponent("Ext/JanData").path)"}"#,
                  to: home.appendingPathComponent("Library/Application Support/Jan/settings.json"))
        #expect(roots(.jan, home: home).contains(moved))
    }

    // MARK: GPT4All, Whisper, MacWhisper

    @Test func gpt4AllReadsItsModelPathSettingAndPythonCache() throws {
        let home = try makeTempDir()
        let custom = try folder(home.appendingPathComponent("GPTModels"))
        let python = try folder(home.appendingPathComponent(".cache/gpt4all"))
        try write("[General]\nmodelPath=\(custom.path)\n", to: home.appendingPathComponent(".config/gpt4all.io/GPT4All.ini"))
        #expect(roots(.gpt4All, home: home) == [custom, python])
    }

    @Test func whisperHonoursXDGCacheHome() throws {
        let home = try makeTempDir()
        let cache = try folder(home.appendingPathComponent("xdg/whisper"))
        #expect(roots(.whisper, home: home, env: ["XDG_CACHE_HOME": home.appendingPathComponent("xdg").path]) == [cache])
    }

    @Test func macWhisperScansBothBuilds() throws {
        let home = try makeTempDir()
        let direct = try folder(home.appendingPathComponent("Library/Application Support/MacWhisper/Models"))
        let store = try folder(home.appendingPathComponent(
            "Library/Containers/com.goodsnooze.MacWhisper/Data/Library/Application Support/MacWhisper/Models"))
        #expect(roots(.macWhisper, home: home) == [direct, store])
    }

    // MARK: llama.cpp, Ollama, AnythingLLM

    @Test func llamaCppFindsOldFilesAndNewHubLayoutInItsCache() async throws {
        let home = try makeTempDir()
        let cache = home.appendingPathComponent("Library/Caches/llama.cpp")
        try writeFile(cache.appendingPathComponent("org_repo_model.gguf"), bytes: 2 * MB)
        try writeFile(cache.appendingPathComponent("models--org--new/blobs/x"), bytes: 2 * MB)
        let items = await Scanner.scan(finders: finders(home: home), minSize: Int64(MB))
        #expect(Set(items.map(\.name)) == ["org_repo_model", "org/new"])
        #expect(items.allSatisfy { $0.tool == .llamaCpp })
    }

    @Test func ollamaReadsTheAppsModelLocationSetting() throws {
        let home = try makeTempDir()
        let moved = home.appendingPathComponent("Ext/Ollama")
        try writeOllamaModel(moved, model: "m", tag: "1", layers: ["a": 10])
        let db = home.appendingPathComponent("Library/Application Support/Ollama/db.sqlite")
        try FileManager.default.createDirectory(at: db.deletingLastPathComponent(), withIntermediateDirectories: true)
        try makeSQLite(db, "CREATE TABLE settings (id INTEGER PRIMARY KEY, models TEXT); INSERT INTO settings (models) VALUES ('\(moved.path)');")
        #expect(roots(.ollama, home: home).contains(moved.canonical))
    }

    @Test func anythingLLMFindsEveryKindOfModel() async throws {
        let home = try makeTempDir()
        let models = home.appendingPathComponent("Library/Application Support/anythingllm-desktop/storage/models")
        try writeFile(models.appendingPathComponent("embedded-lemonade/models--org--chat/blobs/x"), bytes: 2 * MB)
        try writeFile(models.appendingPathComponent("downloaded/old-chat.gguf"), bytes: 2 * MB)
        try writeFile(models.appendingPathComponent("Xenova/all-MiniLM-L6-v2/onnx/model.onnx"), bytes: 2 * MB)
        let items = await Scanner.scan(finders: finders(home: home), minSize: Int64(MB))
        #expect(Set(items.map(\.name)) == ["org/chat", "old-chat", "all-MiniLM-L6-v2"])
        #expect(items.allSatisfy { $0.tool == .anythingLLM })
    }
}
