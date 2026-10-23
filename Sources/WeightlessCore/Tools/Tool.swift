import Foundation

/// An app that downloads models, such as LM Studio or Ollama, or the user's own folders.
/// Everything the rest of the code needs to know about a tool lives in one value.
public struct Tool: Identifiable, Hashable, Sendable {
    /// A named colour. The app turns it into a real colour, so the core stays free of UI code.
    public enum Accent: Sendable, CaseIterable {
        case indigo, brown, yellow, green, teal, purple, pink, gray
    }

    public let id: String
    public let name: String
    /// The SF Symbol shown beside the tool's models.
    public let symbolName: String
    public let accent: Accent
    /// True for folders the user added, which give way to a known tool when both find a model.
    public let isUserFolder: Bool

    public init(id: String, name: String, symbolName: String, accent: Accent, isUserFolder: Bool = false) {
        self.id = id
        self.name = name
        self.symbolName = symbolName
        self.accent = accent
        self.isUserFolder = isUserFolder
    }
}
