import SwiftUI
import WeightlessCore

struct SidebarView: View {
    @Bindable var store: ModelStore

    var body: some View {
        List(selection: selection) {
            Section {
                row(item: .all, name: "All Models", symbol: "square.stack.3d.up", tint: .accentColor,
                    count: store.items.count, bytes: store.totalBytes)
            }
            Section("Sources") {
                ForEach(store.sources) { s in
                    row(item: .source(s.id), name: s.name, symbol: SourceStyle.symbol(for: s.id),
                        tint: SourceStyle.tint(for: s.id), count: s.count, bytes: s.bytes)
                }
            }
        }
        .listStyle(.sidebar)
        .navigationSplitViewColumnWidth(min: 200, ideal: 230)
    }

    /// The list wants an optional selection. Clicking empty space sends nil, which keeps the current view.
    private var selection: Binding<SidebarItem?> {
        Binding(get: { store.sidebarSelection },
                set: { if let item = $0 { store.sidebarSelection = item } })
    }

    private func row(item: SidebarItem, name: String, symbol: String, tint: Color, count: Int, bytes: Int64) -> some View {
        Label {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(name)
                    Text("\(count) \(count == 1 ? "model" : "models")")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text(DiskSize.format(bytes))
                    .font(.callout).monospacedDigit().foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: symbol).foregroundStyle(tint)
        }
        .tag(item)
        .padding(.vertical, 2)
    }
}
