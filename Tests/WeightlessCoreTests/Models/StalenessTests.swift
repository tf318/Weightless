import Foundation
import Testing
@testable import WeightlessCore

@Suite struct StalenessTests {
    func item(lastUsed: Date?) -> ModelItem {
        ModelItem(name: "m", tool: testTool(), format: .gguf, sizeBytes: 1, modified: nil,
                  lastUsed: lastUsed, primaryPath: URL(filePath: "/m"), deletion: .paths([]), webPage: nil)
    }

    @Test func staleAfterNinetyDays() {
        let now = Date()
        #expect(item(lastUsed: now.addingTimeInterval(-91 * 86_400)).isStale(asOf: now))
        #expect(!item(lastUsed: now.addingTimeInterval(-89 * 86_400)).isStale(asOf: now))
    }

    @Test func unknownDateIsNotStale() {
        #expect(!item(lastUsed: nil).isStale(asOf: Date()))
    }
}
