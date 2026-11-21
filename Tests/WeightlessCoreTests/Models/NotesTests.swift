import Foundation
import Testing
@testable import WeightlessCore

@Suite struct NotesTests {
    func item(_ format: ModelFormat, note: String?) -> ModelItem {
        ModelItem(name: "m", tool: testTool(), format: format, sizeBytes: 1, modified: nil, lastUsed: nil,
                  primaryPath: URL(filePath: "/m"), webPage: nil, note: note)
    }

    @Test func ggmlFormatCarriesItsOwnNote() {
        #expect(ModelFormat.ggml.note == "GGML format. llama.cpp replaced it with GGUF in 2023.")
        #expect(ModelFormat.gguf.note == nil)
    }

    @Test func formatNoteAndFinderNoteBothShow() {
        let notes = item(.ggml, note: "1 GB shared with other models").notes
        #expect(notes == ["1 GB shared with other models", "GGML format. llama.cpp replaced it with GGUF in 2023."])
    }

    @Test func noNotesWhenNothingToSay() {
        #expect(item(.gguf, note: nil).notes.isEmpty)
    }
}
