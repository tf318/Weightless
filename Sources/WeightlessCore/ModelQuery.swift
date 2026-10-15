import Foundation

/// What the user is currently looking at: a search term and an optional source filter.
public struct ModelQuery: Equatable, Sendable {
    public var searchText: String
    public var sourceID: String?

    public init(searchText: String = "", sourceID: String? = nil) {
        self.searchText = searchText
        self.sourceID = sourceID
    }

    public func matches(_ item: ModelItem) -> Bool {
        (sourceID == nil || item.sourceID == sourceID)
            && (searchText.isEmpty || item.name.localizedCaseInsensitiveContains(searchText)
                || item.sourceName.localizedCaseInsensitiveContains(searchText))
    }

    public func apply(to items: [ModelItem]) -> [ModelItem] { items.filter(matches) }

    /// The part of `selection` the user can actually see — the only rows actions may touch.
    public func visibleSelection(_ selection: Set<ModelItem.ID>, in items: [ModelItem]) -> Set<ModelItem.ID> {
        Set(apply(to: items).map(\.id)).intersection(selection)
    }
}
