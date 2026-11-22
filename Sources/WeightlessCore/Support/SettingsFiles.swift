import Foundation
import SQLite3

/// Reads single values from the settings files tools keep. Each returns nil when the file
/// or value is missing, so a tool that was never set up costs nothing.
enum SettingsFiles {
    /// A string value at the top level of a JSON file.
    static func json(_ url: URL, key: String) -> String? {
        guard let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let value = object[key] as? String, !value.isEmpty else { return nil }
        return value
    }

    /// The first of `keys` set in an INI file (`key=value` lines).
    static func ini(_ url: URL, keys: [String]) -> String? {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        let pairs = text.split(whereSeparator: \.isNewline).compactMap { line -> (String, String)? in
            let parts = line.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            return parts.count == 2 && !parts[1].isEmpty ? (parts[0], parts[1]) : nil
        }
        return keys.lazy.compactMap { key in pairs.first { $0.0 == key }?.1 }.first
    }

    /// The first text value a query returns from a SQLite database, opened read-only.
    static func sqlite(_ url: URL, query: String) -> String? {
        var db: OpaquePointer?
        guard sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_close(db) }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(statement) }
        guard sqlite3_step(statement) == SQLITE_ROW, let text = sqlite3_column_text(statement, 0) else { return nil }
        let value = String(cString: text)
        return value.isEmpty ? nil : value
    }

    /// A path from a settings file, with `~` expanded.
    static func url(_ path: String?) -> URL? {
        path.map { URL(filePath: ($0.trimmingCharacters(in: .whitespacesAndNewlines) as NSString).expandingTildeInPath) }
    }
}
