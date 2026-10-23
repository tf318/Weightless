import SwiftUI
import UniformTypeIdentifiers
import WeightlessCore

/// What a dragged row carries. Only the model's name, as text, so no other app can act
/// on the model's files. Deletion always goes through the app's own safe path.
struct ModelDragItem: Codable, Transferable {
    let id: ModelItem.ID
    let name: String

    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation(exporting: \.name)
    }
}

/// Remembers which rows a drag picked up, as a fallback when the drag session can't say.
@MainActor @Observable
final class DragTracker {
    private(set) var draggedIDs: Set<ModelItem.ID> = []

    func payload(for item: ModelItem) -> ModelDragItem {
        draggedIDs.insert(item.id)
        return ModelDragItem(id: item.id, name: item.name)
    }

    func reset() { draggedIDs = [] }
}

/// On macOS 26 and later, lets the Dock's Trash accept dragged rows, then hands the
/// dropped models to the app to delete. Earlier versions are left unchanged.
struct TrashDropSupport: ViewModifier {
    let tracker: DragTracker
    let onDrop: (Set<ModelItem.ID>) -> Void

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content
                .dragConfiguration(DragConfiguration(
                    operationsOutsideApp: .init(allowCopy: false, allowMove: false, allowDelete: true)))
                .onDragSessionUpdated { session in
                    guard case .ended(let operation) = session.phase else { return }
                    let fromSession = Set(session.draggedItemIDs(for: ModelItem.ID.self))
                    let ids = fromSession.isEmpty ? tracker.draggedIDs : fromSession
                    tracker.reset()
                    if operation == .delete { onDrop(ids) }
                }
        } else {
            content
        }
    }
}
