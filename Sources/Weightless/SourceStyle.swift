import SwiftUI

/// Visual identity for each source: an SF Symbol and a tint.
enum SourceStyle {
    static func symbol(for sourceID: String) -> String {
        switch sourceID {
        case "lmstudio": "cpu"
        case "ollama": "shippingbox"
        case "huggingface": "face.smiling"
        case "llamacpp": "terminal"
        case "jan": "bubble.left.and.bubble.right"
        case "gpt4all": "sparkles"
        case "docker": "cube"
        case "whisper": "waveform"
        default: "folder"
        }
    }

    static func tint(for sourceID: String) -> Color {
        switch sourceID {
        case "lmstudio": .indigo
        case "ollama": .brown
        case "huggingface": .yellow
        case "llamacpp": .green
        case "jan": .teal
        case "gpt4all": .purple
        case "docker": .blue
        case "whisper": .pink
        default: .gray
        }
    }
}
