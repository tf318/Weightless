// Draws the disk image window's background, an arrow from the app to Applications with a
// short hint, at 1x and 2x. The slate blue is a mid-tone, so Finder's icon names stay
// readable whether it draws them in black (light mode) or white (dark mode).
// Usage: swift scripts/make-dmg-background.swift <output-folder>
import AppKit
import SwiftUI

struct Arrow: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        path.move(to: CGPoint(x: rect.maxX - 16, y: rect.midY - 14))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX - 16, y: rect.midY + 14))
        return path
    }
}

/// 540 by 360 points. The icons sit at (140, 170) and (400, 170), set in build-dmg.sh.
struct Background: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.42, green: 0.50, blue: 0.64),
                                    Color(red: 0.33, green: 0.41, blue: 0.54)],
                           startPoint: .top, endPoint: .bottom)
            Arrow()
                .stroke(.white.opacity(0.85), style: .init(lineWidth: 5, lineCap: .round, lineJoin: .round))
                .frame(width: 96, height: 32)
                .position(x: 270, y: 162)
            Text("Drag Weightless to Applications to install it")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.white.opacity(0.9))
                .position(x: 270, y: 300)
        }
        .frame(width: 540, height: 360)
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
