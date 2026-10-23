import Foundation

/// What the user is looking at. That is a search term, plus optionally a single tool.
public struct ModelQuery: Equatable, Sendable {
    public var searchText: String
    public var toolID: Tool.ID?

    public init(searchText: String = "", toolID: Tool.ID? = nil) {
        self.searchText = searchText
        self.toolID = toolID
    }

    public func matches(_ item: ModelItem) -> Bool {
        (toolID == nil || item.tool.id == toolID)
            && (searchText.isEmpty || item.name.localizedCaseInsensitiveContains(searchText)
                || item.tool.name.localizedCaseInsensitiveContains(searchText))
    }

    public func apply(to items: [ModelItem]) -> [ModelItem] { items.filter(matches) }

    /// The part of `selection` the user can actually see — the only rows actions may touch.
    public func visibleSelection(_ selection: Set<ModelItem.ID>, in items: [ModelItem]) -> Set<ModelItem.ID> {
        Set(apply(to: items).map(\.id)).intersection(selection)
    }
}
