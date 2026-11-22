import Foundation

/// An app that downloads models, such as LM Studio or Ollama, or the user's own folders.
/// This value says how the app shows the tool. Where the tool keeps its models lives with
/// the tool's finder, in its own file.
public struct Tool: Identifiable, Hashable, Sendable {
    /// A named colour. The app turns it into a real colour, so the core stays free of UI code.
    public enum Accent: Sendable {
        case indigo, brown, orange, green, teal, purple, pink, red, blue, cyan, gray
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
