import CryptoKit
import SQLite3
import Foundation
import WeightlessCore

/// All of a test run's throwaway folders live in one parent folder. Folders left by an
/// earlier run are removed when this run starts, and this run's are removed when it ends.
private let testRunFolder: URL = {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("WeightlessTests", isDirectory: true)
    removeTestRunFolder()
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    atexit { removeTestRunFolder() }
    return folder
}()

/// Removes the test folder, first making locked test folders deletable again.
private func removeTestRunFolder() {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("WeightlessTests", isDirectory: true)
    if let e = FileManager.default.enumerator(atPath: folder.path) {
        for case let path as String in e {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.appendingPathComponent(path).path)
        }
    }
    try? FileManager.default.removeItem(at: folder)
}

func makeTempDir() throws -> URL {
    let url = testRunFolder.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url.resolvingSymlinksInPath()
}

func writeFile(_ url: URL, bytes: Int) throws {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    // Non-zero pattern so APFS can't store it sparsely.
    try Data(repeating: 0xA5, count: bytes).write(to: url)
}

let MB = 1_000_000

/// A realistic 64-hex sha256 digest derived from a short readable label.
func digestHex(_ label: String) -> String {
    SHA256.hash(data: Data(label.utf8)).map { String(format: "%02x", $0) }.joined()
}

/// Blob file for a fixture layer label.
func ollamaBlob(_ root: URL, _ label: String) -> URL {
    root.appendingPathComponent("blobs/sha256-\(digestHex(label))")
}

/// Writes an Ollama-style manifest and its blobs under `root` (= ".../models").
/// `layers` maps a layer label → blob size; blobs already present are left alone.
@discardableResult
func writeOllamaModel(_ root: URL, namespace: String = "library", model: String, tag: String,
                      layers: [String: Int]) throws -> URL {
    for (label, size) in layers {
        let blob = ollamaBlob(root, label)
        if !FileManager.default.fileExists(atPath: blob.path) { try writeFile(blob, bytes: size) }
    }
    let manifest = root.appendingPathComponent("manifests/registry.ollama.ai/\(namespace)/\(model)/\(tag)")
    let layerJSON = layers.keys.sorted().map { #"{"digest":"sha256:\#(digestHex($0))","size":1}"# }.joined(separator: ",")
    try FileManager.default.createDirectory(at: manifest.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(#"{"schemaVersion":2,"config":{"digest":"sha256:\#(digestHex("cfg" + model + tag))"},"layers":[\#(layerJSON)]}"#.utf8)
        .write(to: manifest)
    return manifest
}

/// A stand-in tool for tests that don't care which tool found a model.
func testTool(_ id: String = "test", isUserFolder: Bool = false) -> Tool {
    Tool(id: id, name: id.capitalized, symbolName: "folder", accent: .gray, isUserFolder: isUserFolder)
}

/// The files a finder plans to remove for one of its models.
func plannedFiles(_ source: some ModelFinder, _ item: ModelItem?) -> [URL]? {
    guard let item else { return nil }
    return source.filesToDelete(for: [item])[item.id]
}

/// Creates a SQLite database file and runs `sql` in it.
func makeSQLite(_ url: URL, _ sql: String) throws {
    var db: OpaquePointer?
    guard sqlite3_open(url.path, &db) == SQLITE_OK else { throw CocoaError(.fileWriteUnknown) }
    defer { sqlite3_close(db) }
    guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else { throw CocoaError(.fileWriteUnknown) }
}
