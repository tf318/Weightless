import Foundation
import Observation

/// Checks GitHub for a newer release when you choose Check for Updates. It contacts GitHub
/// only then, and sends nothing but the request itself.
@MainActor @Observable
final class Updates {
    struct Release: Equatable {
        let version: String
        let notes: String
        /// The disk image, or the release page when the release has none.
        let download: URL
    }

    enum Result: Equatable {
        case upToDate(String)
        case available(Release)
        case failed(String)
    }

    /// The outcome of the last check.
    private(set) var result: Result?
    private(set) var isChecking = false

    let currentVersion: String
    private let fetchLatest: @Sendable () async throws -> Data

    init(currentVersion: String, fetchLatest: @escaping @Sendable () async throws -> Data) {
        self.currentVersion = currentVersion
        self.fetchLatest = fetchLatest
    }

    /// The running app, asking GitHub's API for the latest published release.
    static let live = Updates(
        currentVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0",
        fetchLatest: {
            var request = URLRequest(url: URL(string: "https://api.github.com/repos/tf318/Weightless/releases/latest")!,
                                     timeoutInterval: 15)
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            request.setValue("Weightless", forHTTPHeaderField: "User-Agent")   // GitHub requires one
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode == 404 {
                throw CheckError("No releases have been published yet.")
            }
            return data
        })

    func check() async {
        guard !isChecking else { return }
        isChecking = true
        defer { isChecking = false }
        do {
            let latest = try JSONDecoder().decode(LatestRelease.self, from: try await fetchLatest())
            let version = latest.tag_name.trimmingPrefix("v")
            guard Self.isNewer(String(version), than: currentVersion) else {
                result = .upToDate(currentVersion)
                return
            }
            let image = latest.assets.first { $0.name.hasSuffix(".dmg") }?.browser_download_url
            result = .available(Release(version: String(version), notes: latest.body ?? "",
                                        download: image ?? latest.html_url))
        } catch let error as CheckError {
            result = .failed(error.message)
        } catch {
            result = .failed(error.localizedDescription)
        }
    }

    /// Compares versions number by number, so 1.10 is newer than 1.9, and 1.0 equals 1.0.0.
    nonisolated static func isNewer(_ candidate: String, than current: String) -> Bool {
        func parts(_ v: String) -> [Int] { v.trimmingPrefix("v").split(separator: ".").map { Int($0) ?? 0 } }
        let (a, b) = (parts(candidate), parts(current))
        for i in 0..<max(a.count, b.count) {
            let (x, y) = (i < a.count ? a[i] : 0, i < b.count ? b[i] : 0)
            if x != y { return x > y }
        }
        return false
    }

    /// The fields used from GitHub's reply, named as GitHub names them.
    private struct LatestRelease: Decodable {
        struct Asset: Decodable {
            let name: String
            let browser_download_url: URL
        }
        let tag_name: String
        let body: String?
        let html_url: URL
        let assets: [Asset]
    }

    private struct CheckError: Error {
        let message: String
        init(_ message: String) { self.message = message }
    }
}
