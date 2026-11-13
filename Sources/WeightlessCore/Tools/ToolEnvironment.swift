import Foundation

/// Where the tools look on this Mac: the home folder plus any folder settings made with
/// environment variables. Passed in, so tests can use a throwaway home folder.
public struct ToolEnvironment: Sendable {
    public let home: URL
    private let variable: @Sendable (String) -> String?

    public init(home: URL, variable: @escaping @Sendable (String) -> String?) {
        self.home = home
        self.variable = variable
    }

    public init(home: URL, variables: [String: String]) {
        self.init(home: home, variable: { variables[$0] })
    }

    /// The real Mac. Apps opened from the Dock don't inherit shell variables, so this also
    /// reads variables set with `launchctl setenv`.
    /// Each variable is looked up once per launch, since asking `launchctl` starts a process.
    public static let live: ToolEnvironment = {
        let cache = VariableCache()
        return ToolEnvironment(home: FileManager.default.homeDirectoryForCurrentUser, variable: { name in
            cache.value(for: name) { ProcessInfo.processInfo.environment[name] ?? launchctlGetenv(name) }
        })
    }()

    /// A path inside the home folder.
    public func path(_ relative: String) -> URL {
        home.appending(path: relative)
    }

    /// The folder named by an environment variable, if it is set.
    public func folder(fromVariable name: String) -> URL? {
        guard let value = variable(name), !value.isEmpty else { return nil }
        return URL(filePath: (value as NSString).expandingTildeInPath)
    }

    private static func launchctlGetenv(_ name: String) -> String? {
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

/// Remembers variable lookups, safely across threads.
private final class VariableCache: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [String: String?] = [:]

    func value(for name: String, lookUp: () -> String?) -> String? {
        lock.lock()
        defer { lock.unlock() }
        if let cached = values[name] { return cached }
        let value = lookUp()
        values[name] = value
        return value
    }
}
