import Foundation

/// Settings storage for one test. macOS saves each one as a file in ~/Library/Preferences,
/// so every one this run makes is removed when the run ends.
func testDefaults() -> UserDefaults {
    _ = cleanupAtExit
    let name = "\(testDefaultsPrefix)\(UUID().uuidString)"
    return UserDefaults(suiteName: name)!
}

private let testDefaultsPrefix = "WeightlessTests-"

private let cleanupAtExit: Void = {
    atexit { removeTestDefaults() }
}()

private func removeTestDefaults() {
    let folder = FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Preferences")
    let files = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
    for file in files where file.hasPrefix(testDefaultsPrefix) && file.hasSuffix(".plist") {
        UserDefaults.standard.removePersistentDomain(forName: String(file.dropLast(".plist".count)))
        try? FileManager.default.removeItem(at: folder.appending(path: file))
    }
}
