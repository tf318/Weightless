import Foundation
import Testing
@testable import ModelCleanupCore

@Suite struct DiskSizeTests {
    @Test func sizeOfDirectorySumsFiles() throws {
        let dir = try makeTempDir()
        try writeFile(dir.appendingPathComponent("a.bin"), bytes: MB)
        try writeFile(dir.appendingPathComponent("sub/b.bin"), bytes: MB)
        let size = DiskSize.allocatedSize(of: dir)
        #expect(size >= 2_000_000 && size < 2_200_000)
    }

    @Test func hardlinkCountedOnce() throws {
        let dir = try makeTempDir()
        let f = dir.appendingPathComponent("a.bin")
        try writeFile(f, bytes: MB)
        try FileManager.default.linkItem(at: f, to: dir.appendingPathComponent("link.bin"))
        let size = DiskSize.allocatedSize(of: dir)
        #expect(size >= 1_000_000 && size < 1_100_000)
    }

    @Test func symlinkNotFollowed() throws {
        let other = try makeTempDir()
        let target = other.appendingPathComponent("big.bin")
        try writeFile(target, bytes: MB)
        let dir = try makeTempDir()
        try FileManager.default.createSymbolicLink(at: dir.appendingPathComponent("l.bin"), withDestinationURL: target)
        #expect(DiskSize.allocatedSize(of: dir) < 100_000)
    }

    @Test func formatIsHumanReadable() {
        #expect(DiskSize.format(1_500_000_000).contains("GB"))
    }
}
