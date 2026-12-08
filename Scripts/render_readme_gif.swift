// Renders the example widget's 16 animation frames (same drawing code as
// Example/FishtankWidget/FishtankWidget.swift) into a looping 8 FPS GIF.
// Usage:
//   swiftc -O Scripts/render_readme_gif.swift -o /tmp/render_gif
//   /tmp/render_gif docs/fishtank-widget-small.gif small
//   /tmp/render_gif docs/fishtank-widget-medium.gif medium
import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

let frameCount = 16
// Widget sizes on a 6.1" iPhone, in points.
let size: CGSize = CommandLine.arguments.count > 2 && CommandLine.arguments[2] == "small"
    ? CGSize(width: 158, height: 158)  // systemSmall
    : CGSize(width: 338, height: 158)  // systemMedium
let widgetCornerRadius: CGFloat = 22
let scale: CGFloat = 2

struct Frame: View {
    let index: Int
    var body: some View {
        let half = frameCount / 2
        let swimmingRight = index < half
        let progress = Double(index % half) / Double(half)
        let eased = (1 - cos(progress * .pi)) / 2
        let fishSize = min(size.width, size.height) * 0.34
        let travel = (size.width - fishSize) / 2 - 8
        let x = swimmingRight ? -travel + 2 * travel * eased : travel - 2 * travel * eased
        return ZStack {
            LinearGradient(
                colors: [Color(red: 0.10, green: 0.55, blue: 0.95), Color(red: 0.02, green: 0.20, blue: 0.55)],
                startPoint: .top,
                endPoint: .bottom
            )
            Image(systemName: "fish.fill")
                .resizable()
                .scaledToFit()
                .frame(width: fishSize, height: fishSize)
                .foregroundStyle(Color.orange)
                .scaleEffect(x: swimmingRight ? 1 : -1, y: 1)
                .offset(x: x)
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: widgetCornerRadius, style: .continuous))
        .padding(6)
    }
}

@MainActor func run() {
    let out = URL(fileURLWithPath: CommandLine.arguments[1])
    guard let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.gif.identifier as CFString, frameCount, nil) else {
        fatalError("cannot create GIF")
    }
    CGImageDestinationSetProperties(dest, [
        kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0],
    ] as CFDictionary)
    let frameProps = [kCGImagePropertyGIFDictionary: [
        kCGImagePropertyGIFDelayTime: 0.125,
        kCGImagePropertyGIFUnclampedDelayTime: 0.125,
    ]] as CFDictionary
    for i in 0..<frameCount {
        let renderer = ImageRenderer(content: Frame(index: i))
        renderer.scale = scale
        guard let image = renderer.cgImage else { fatalError("render failed for frame \(i)") }
        CGImageDestinationAddImage(dest, image, frameProps)
    }
    guard CGImageDestinationFinalize(dest) else { fatalError("finalize failed") }
    print("wrote \(out.path)")
}

MainActor.assumeIsolated { run() }
