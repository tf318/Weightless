import Foundation
import Testing
@testable import Weightless

private func releaseJSON(tag: String, assets: [String] = ["Weightless.dmg"]) -> Data {
    let list = assets.map { #"{"name":"\#($0)","browser_download_url":"https://github.com/tf318/Weightless/releases/download/\#(tag)/\#($0)"}"# }
    return Data(#"{"tag_name":"\#(tag)","body":"Faster scans.","html_url":"https://github.com/tf318/Weightless/releases/tag/\#(tag)","assets":[\#(list.joined(separator: ","))]}"#.utf8)
}

struct VersionTests {
    @Test func comparesNumberByNumber() {
        #expect(Updates.isNewer("0.2.0", than: "0.1.0"))
        #expect(Updates.isNewer("v1.10.0", than: "1.9.9"))
        #expect(!Updates.isNewer("1.0", than: "1.0.0"))
        #expect(!Updates.isNewer("0.1.0", than: "0.2.0"))
    }
}

@MainActor @Suite struct UpdatesTests {
    @Test func newerReleaseOffersTheDiskImage() async {
        let updates = Updates(currentVersion: "0.1.0") { releaseJSON(tag: "v0.2.0") }
        await updates.check()
        guard case .available(let release) = updates.result else { Issue.record("expected an update"); return }
        #expect(release.version == "0.2.0")
        #expect(release.notes == "Faster scans.")
        #expect(release.download.lastPathComponent == "Weightless.dmg")
    }

    @Test func releaseWithoutDiskImageOpensItsPage() async {
        let updates = Updates(currentVersion: "0.1.0") { releaseJSON(tag: "v0.2.0", assets: []) }
        await updates.check()
        guard case .available(let release) = updates.result else { Issue.record("expected an update"); return }
        #expect(release.download.absoluteString.hasSuffix("/releases/tag/v0.2.0"))
    }

    @Test func sameVersionIsUpToDate() async {
        let updates = Updates(currentVersion: "0.2.0") { releaseJSON(tag: "v0.2.0") }
        await updates.check()
        #expect(updates.result == .upToDate("0.2.0"))
    }

    @Test func noPublishedReleaseMeansUpToDate() async {
        let updates = Updates(currentVersion: "0.1.0") { nil }
        await updates.check()
        #expect(updates.result == .upToDate("0.1.0"))
    }

    @Test func networkFailureIsReported() async {
        let updates = Updates(currentVersion: "0.1.0") { throw URLError(.notConnectedToInternet) }
        await updates.check()
        guard case .failed = updates.result else { Issue.record("expected a failure"); return }
    }

    @Test func unreadableReplyIsReported() async {
        let updates = Updates(currentVersion: "0.1.0") { Data("not json".utf8) }
        await updates.check()
        guard case .failed = updates.result else { Issue.record("expected a failure"); return }
    }
}
