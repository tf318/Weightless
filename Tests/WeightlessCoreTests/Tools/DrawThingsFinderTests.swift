import Foundation
import Testing
@testable import WeightlessCore

/// Draw Things keeps each model as a `.ckpt` file, often with a `.ckpt-tensordata` companion.
@Suite struct DrawThingsFinderTests {
    @Test func modelIncludesItsCompanionFile() throws {
        let root = try makeTempDir()
        try writeFile(root.appendingPathComponent("flux_1_schnell_q8p.ckpt"), bytes: MB)
        try writeFile(root.appendingPathComponent("flux_1_schnell_q8p.ckpt-tensordata"), bytes: 3 * MB)
        try writeFile(root.appendingPathComponent("custom.json"), bytes: 10)
        let finder = DrawThingsFinder(root: root)
        let item = try #require(finder.scan().first)
        #expect(finder.scan().count == 1)
        #expect(item.name == "flux_1_schnell_q8p")
        #expect(item.sizeBytes >= Int64(4 * MB))
        #expect(Set(plannedFiles(finder, item) ?? []) == [
            root.appendingPathComponent("flux_1_schnell_q8p.ckpt").canonical,
            root.appendingPathComponent("flux_1_schnell_q8p.ckpt-tensordata").canonical,
        ])
    }

    @Test func modelWithoutCompanionStillListed() throws {
        let root = try makeTempDir()
        try writeFile(root.appendingPathComponent("sd_v1.5_lora_f16.ckpt"), bytes: MB)
        #expect(DrawThingsFinder(root: root).scan().map(\.name) == ["sd_v1.5_lora_f16"])
    }
}
