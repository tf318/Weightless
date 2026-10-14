import Foundation
import Testing
@testable import ModelCleanupCore

@Suite struct ModelQueryTests {
    func item(_ name: String, _ source: String) -> ModelItem {
        ModelItem(name: name, sourceID: source, sourceName: source.capitalized, format: .gguf, sizeBytes: 1,
                  modified: nil, lastUsed: nil, primaryPath: URL(filePath: "/x/\(name)"), deletion: .paths([]))
    }

    @Test func filtersBySourceAndSearch() {
        let items = [item("qwen", "ollama"), item("llama", "ollama"), item("qwen-mlx", "huggingface")]
        let q = ModelQuery(searchText: "qwen", sourceID: "ollama")
        #expect(q.apply(to: items).map(\.name) == ["qwen"])
    }

    @Test func actionableSelectionExcludesHiddenRows() {
        let items = [item("a", "ollama"), item("b", "huggingface")]
        let q = ModelQuery(searchText: "", sourceID: "ollama")
        #expect(q.visibleSelection(Set(items.map(\.id)), in: items)
                == [items[0].id])
    }
}
