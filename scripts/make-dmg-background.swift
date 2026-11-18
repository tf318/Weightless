// Draws the disk image window's background at 1x and 2x: the app's name and a short hint
// in Apple's system font, over a soft light backdrop, with a fine arrow between the icons.
// Usage: swift scripts/make-dmg-background.swift <output-folder>
import AppKit
import SwiftUI

/// Apple's text colours from apple.com: near-black for titles, grey for secondary text.
let titleColour = Color(red: 0.114, green: 0.114, blue: 0.122)       // #1D1D1F
let secondaryColour = Color(red: 0.431, green: 0.431, blue: 0.451)   // #6E6E73

/// A fine arrow with a rounded head.
struct Arrow: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.midY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.midY))
        p.move(to: CGPoint(x: r.maxX - 11, y: r.midY - 10))
        p.addLine(to: CGPoint(x: r.maxX, y: r.midY))
        p.addLine(to: CGPoint(x: r.maxX - 11, y: r.midY + 10))
        return p
    }
}

/// 640 by 400 points. The icons sit at (170, 215) and (470, 215), set in build-dmg.sh.
struct Background: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(white: 0.985), Color(red: 0.925, green: 0.933, blue: 0.950)],
                           startPoint: .top, endPoint: .bottom)
            // A faint glow behind the icons draws the eye to them.
            RadialGradient(colors: [.white.opacity(0.9), .white.opacity(0)], center: .center,
                           startRadius: 0, endRadius: 260)
                .frame(width: 640, height: 400).position(x: 320, y: 225)

            VStack(spacing: 6) {
                Text("Weightless")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(titleColour)
                Text("Drag Weightless to Applications to install")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(secondaryColour)
            }
            .position(x: 320, y: 74)

            Arrow()
                .stroke(Color(red: 0.70, green: 0.71, blue: 0.75),
                        style: .init(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                .frame(width: 84, height: 24)
                .position(x: 320, y: 207)
        }
        .frame(width: 640, height: 400)
    }
}

let folder = URL(filePath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")
MainActor.assumeIsolated {
    for (scale, name) in [(1.0, "background.png"), (2.0, "background@2x.png")] {
        let renderer = ImageRenderer(content: Background())
        renderer.scale = scale
        guard let cg = renderer.cgImage,
              let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else {
            fatalError("Could not render the background")
        }
        try! png.write(to: folder.appending(path: name))
    }
}
