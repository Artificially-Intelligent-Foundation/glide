import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// macOS squircle (superellipse) mask, 824/1024 content box, transparent outside.

let args = CommandLine.arguments
guard args.count >= 3 else {
    FileHandle.standardError.write(Data("usage: make-icon.swift <input.png> <outdir>\n".utf8))
    exit(1)
}
let inputURL = URL(fileURLWithPath: args[1])
let outDir = URL(fileURLWithPath: args[2])
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let canvas = 1024
let content = 824.0
let exponent = 5.0

func squirclePath(size: CGFloat, inset: CGFloat) -> CGPath {
    let path = CGMutablePath()
    let half = size / 2
    let radius = (size - inset * 2) / 2
    let steps = 1440
    for step in 0...steps {
        let angle = Double(step) / Double(steps) * 2 * .pi
        let cosA = cos(angle), sinA = sin(angle)
        let x = copysign(pow(abs(cosA), 2.0 / exponent), cosA)
        let y = copysign(pow(abs(sinA), 2.0 / exponent), sinA)
        let point = CGPoint(x: half + x * radius, y: half + y * radius)
        if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
    }
    path.closeSubpath()
    return path
}

func sourceImage() -> CGImage? {
    guard let src = CGImageSourceCreateWithURL(inputURL as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
    return image
}

func render(pixels: Int) -> CGImage? {
    guard let image = sourceImage() else { return nil }
    guard let context = CGContext(data: nil, width: pixels, height: pixels,
                                  bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return nil }
    let scale = CGFloat(pixels) / CGFloat(canvas)
    context.interpolationQuality = .high
    context.clear(CGRect(x: 0, y: 0, width: pixels, height: pixels))

    let inset = (CGFloat(canvas) - CGFloat(content)) / 2 * scale
    context.addPath(squirclePath(size: CGFloat(pixels), inset: inset))
    context.clip()

    let box = CGRect(x: inset, y: inset,
                     width: CGFloat(pixels) - inset * 2,
                     height: CGFloat(pixels) - inset * 2)
    context.draw(image, in: box)
    return context.makeImage()
}

func writePNG(_ image: CGImage, to url: URL) {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL,
                                                     UTType.png.identifier as CFString, 1, nil)
    else { return }
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
}

func writeJPEG(_ image: CGImage, to url: URL, quality: Double) {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL,
                                                     UTType.jpeg.identifier as CFString, 1, nil)
    else { return }
    CGImageDestinationAddImage(dest, image,
                               [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
    CGImageDestinationFinalize(dest)
}

let iconset = outDir.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

let variants: [(Int, String)] = [
    (16, "icon_16x16.png"), (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"), (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"), (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"), (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"), (1024, "icon_512x512@2x.png"),
]

for (size, name) in variants {
    guard let image = render(pixels: size) else { continue }
    writePNG(image, to: iconset.appendingPathComponent(name))
}

if let master = render(pixels: 1024) {
    writePNG(master, to: outDir.appendingPathComponent("AppIcon.png"))
    writeJPEG(master, to: outDir.appendingPathComponent("AppIcon.jpg"), quality: 0.82)
}

print("icon written to \(outDir.path)")
