import Foundation

/// Knows where popular local-inference tools keep their models.
/// To support a new tool, add an entry here (usually a `GenericFileSource`).
public enum SourceRegistry {
    /// Looks up a variable set via `launchctl setenv` (GUI apps don't inherit shell env).
    public typealias EnvLookup = @Sendable (String) -> String?

    public static func builtInSources(
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        env: [String: String] = ProcessInfo.processInfo.environment,
        launchctlEnv: EnvLookup = launchctlGetenv
    ) -> [any ModelSource] {
        func lookup(_ name: String) -> URL? {
            (env[name] ?? launchctlEnv(name)).flatMap { $0.isEmpty ? nil : URL(filePath: $0) }
        }
        func h(_ path: String) -> URL { home.appending(path: path) }

        let hfHub = lookup("HF_HUB_CACHE") ?? lookup("HF_HOME")?.appending(path: "hub") ?? h(".cache/huggingface/hub")
        let ollama = lookup("OLLAMA_MODELS") ?? h(".ollama/models")
        let llamaCache = lookup("LLAMA_CACHE") ?? h("Library/Caches/llama.cpp")
        let lmStudioRoots = [h(".lmstudio/models"), h(".cache/lm-studio/models")]
            + [lmStudioDownloadsFolder(home: home)].compactMap { $0 }

        let candidates: [any ModelSource] = [
            GenericFileSource(id: "lmstudio", displayName: "LM Studio", roots: existing(lmStudioRoots), groupDepth: 2),
            OllamaSource(root: ollama),
            HuggingFaceHubSource(root: hfHub),
            GenericFileSource(id: "llamacpp", displayName: "llama.cpp", roots: existing([llamaCache])),
            GenericFileSource(id: "jan", displayName: "Jan", roots: existing([
                h("Library/Application Support/Jan/data/models"), h("jan/models")])),
            GenericFileSource(id: "gpt4all", displayName: "GPT4All", roots: existing([
                h("Library/Application Support/nomic.ai/GPT4All")])),
            GenericFileSource(id: "docker", displayName: "Docker Model Runner", roots: existing([h(".docker/models")])),
            GenericFileSource(id: "whisper", displayName: "Whisper", roots: existing([h(".cache/whisper")])),
        ]
        return candidates.filter { !existing($0.roots).isEmpty }
    }

    /// Folders the user added. Subtrees owned by built-in sources are skipped so nothing is listed twice.
    public static func customSource(folders: [URL], excluding: [URL]) -> any ModelSource {
        GenericFileSource(id: "custom", displayName: "Custom folders", roots: existing(folders), excluding: excluding)
    }

    /// Existing directories, symlinks resolved, with duplicates and folders nested inside
    /// another listed folder removed (the outer folder already covers them).
    static func existing(_ urls: [URL]) -> [URL] {
        let dirs = urls.map(\.resolvedRoot).filter { url in
            var isDir: ObjCBool = false
            return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue
        }
        var result: [URL] = []
        for url in dirs where !result.contains(where: { url.isWithin($0) }) {
            result.removeAll { $0.isWithin(url) }
            result.append(url)
        }
        return result
    }

    static func lmStudioDownloadsFolder(home: URL) -> URL? {
        let settings = home.appending(path: ".lmstudio/settings.json")
        guard let data = try? Data(contentsOf: settings),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let path = json["downloadsFolder"] as? String, !path.isEmpty else { return nil }
        return URL(filePath: (path as NSString).expandingTildeInPath)
    }

    public static let launchctlGetenv: EnvLookup = { name in
        let process = Process()
        process.executableURL = URL(filePath: "/bin/launchctl")
        process.arguments = ["getenv", name]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }
        process.waitUntilExit()
        let out = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return out.isEmpty ? nil : out
    }
}
