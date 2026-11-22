import SwiftUI
import WeightlessCore

extension Tool {
    /// The tool's accent as a real colour. The switch covers every accent, so the
    /// compiler flags any new one that has no colour yet.
    var color: Color {
        switch accent {
        case .indigo: .indigo
        case .brown: .brown
        case .orange: .orange
        case .green: .green
        case .teal: .teal
        case .purple: .purple
        case .pink: .pink
        case .red: .red
        case .blue: .blue
        case .cyan: .cyan
        case .gray: .gray
        }
    }
}

/// The tool's symbol in its colour, used in the sidebar, table and delete dialog.
struct ToolIcon: View {
    let tool: Tool

    var body: some View {
        Image(systemName: tool.symbolName).foregroundStyle(tool.color)
    }
}
