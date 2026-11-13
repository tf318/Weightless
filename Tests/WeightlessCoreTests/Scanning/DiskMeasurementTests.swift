import Foundation
import Testing
@testable import WeightlessCore

@Suite struct DiskMeasurementTests {
    @Test func picksTheLatestDatesAcrossAFolder() throws {
        let dir = try makeTempDir()
        let old = dir.appendingPathComponent("old.bin"), new = dir.appendingPathComponent("new.bin")
        try writeFile(old, bytes: 10)
        try writeFile(new, bytes: 10)
        let early = Date(timeIntervalSince1970: 1_000_000_000), late = Date(timeIntervalSince1970: 1_700_000_000)
        try FileManager.default.setAttributes([.modificationDate: early], ofItemAtPath: old.path)
        try FileManager.default.setAttributes([.modificationDate: late], ofItemAtPath: new.path)
        #expect(DiskMeasurement.of(dir).modified == late)
    }
}
