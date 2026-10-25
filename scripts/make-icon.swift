// Draws the Weightless app icon, a white feather floating on a soft blue tile, and writes
// a 1024-point PNG. scripts/make-icon.sh turns it into Resources/AppIcon.icns.
// Usage: swift scripts/make-icon.swift <output.png>
import AppKit
import SwiftUI

/// One side of the feather's vane, drawn in a unit box (0...1 tall, x from the shaft outwards).
/// `width` is the side's widest point, and `notch` is where a thin split cuts the edge.
struct Vane: Shape {
    var width: CGFloat
    var notch: CGFloat
    var mirrored = false

    func path(in rect: CGRect) -> Path {
        let w = rect.width * width, h = rect.height
        let s: CGFloat = mirrored ? 1 : -1
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.midX + s * x * w, y: rect.minY + y * h) }
        var path = Path()
        path.move(to: p(0, 0))
        path.addCurve(to: p(0.96, notch - 0.02), control1: p(0.30, 0.02), control2: p(0.80, notch - 0.16))
        path.addLine(to: p(0.70, notch + 0.03))            // a thin split, angled like the barbs
        path.addLine(to: p(1.00, notch + 0.02))
        path.addCurve(to: p(0.10, 0.80), control1: p(1.18, notch + 0.20), control2: p(0.55, 0.74))
        path.addLine(to: p(0, 0.82))
        path.closeSubpath()
        return path
    }
}

/// Faint barb lines running from the shaft to the edge, angled towards the tip.
struct Barbs: Shape {
    var mirrored = false

    func path(in rect: CGRect) -> Path {
        let s: CGFloat = mirrored ? 1 : -1
        var path = Path()
        for i in 1...9 {
            let y = rect.minY + rect.height * (0.08 + CGFloat(i) * 0.075)
            path.move(to: CGPoint(x: rect.midX, y: y))
            path.addQuadCurve(to: CGPoint(x: rect.midX + s * rect.width * 0.45, y: y - rect.height * 0.10),
                              control: CGPoint(x: rect.midX + s * rect.width * 0.20, y: y - rect.height * 0.02))
        }
        return path
    }
}

/// The feather's central shaft, slightly curved, running past the vane as a bare quill.
struct Shaft: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.02))
        path.addQuadCurve(to: CGPoint(x: rect.midX - rect.width * 0.03, y: rect.maxY),
                          control: CGPoint(x: rect.midX + rect.width * 0.04, y: rect.midY))
        return path
    }
}

struct Feather: View {
    private let barbColor = Color(red: 0.62, green: 0.72, blue: 0.92)

    var body: some View {
        ZStack {
            Vane(width: 0.40, notch: 0.30).fill(.white)
            Vane(width: 0.48, notch: 0.50, mirrored: true).fill(Color(white: 0.96))
            Barbs().stroke(barbColor.opacity(0.35), lineWidth: 2.5)
                .mask(Vane(width: 0.40, notch: 0.30))
            Barbs(mirrored: true).stroke(barbColor.opacity(0.35), lineWidth: 2.5)
                .mask(Vane(width: 0.48, notch: 0.50, mirrored: true))
            Shaft().stroke(Color(red: 0.78, green: 0.85, blue: 0.97),
                           style: .init(lineWidth: 10, lineCap: .round))
        }
        .frame(width: 300, height: 700)
    }
}

struct AppIcon: View {
    var body: some View {
        ZStack {
            // macOS icon grid: an 824-point tile with continuous corners, centred on 1024.
            RoundedRectangle(cornerRadius: 185, style: .continuous)
                .fill(LinearGradient(colors: [Color(red: 0.55, green: 0.82, blue: 1.00),
                                              Color(red: 0.25, green: 0.42, blue: 0.95)],
                                     startPoint: .top, endPoint: .bottom))
                .overlay(RoundedRectangle(cornerRadius: 185, style: .continuous)
                    .strokeBorder(.white.opacity(0.25), lineWidth: 2))
                .frame(width: 824, height: 824)
                .shadow(color: .black.opacity(0.28), radius: 18, y: 10)

            // A soft shadow far below the feather makes it look like it floats.
            Ellipse().fill(.black.opacity(0.14)).frame(width: 260, height: 30).blur(radius: 16).offset(y: 318)

            Feather()
                .rotationEffect(.degrees(-32))
                .shadow(color: Color(red: 0.1, green: 0.2, blue: 0.5).opacity(0.35), radius: 14, y: 12)
                .offset(y: -24)
        }
        .frame(width: 1024, height: 1024)
    }
}

let output = URL(filePath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.png")
MainActor.assumeIsolated {
    let renderer = ImageRenderer(content: AppIcon())
    renderer.scale = 1
    guard let image = renderer.nsImage,
          let tiff = image.tiffRepresentation,
          let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else {
        fatalError("Could not render the icon")
    }
    try! png.write(to: output)
}
print("Wrote \(output.path)")
