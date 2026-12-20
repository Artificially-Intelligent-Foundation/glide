import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

let width = 660, height = 420
let cs = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                          bytesPerRow: 0, space: cs,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { exit(1) }

ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

// Arrow between the app icon slot and the Applications drop link.
let arrowY = CGFloat(height) / 2
let start = CGPoint(x: 250, y: arrowY)
let end = CGPoint(x: 410, y: arrowY)
ctx.setStrokeColor(CGColor(red: 0.35, green: 0.35, blue: 0.38, alpha: 1))
ctx.setLineWidth(6)
ctx.setLineCap(.round)
ctx.move(to: start)
ctx.addLine(to: CGPoint(x: end.x - 18, y: end.y))
ctx.strokePath()

ctx.move(to: CGPoint(x: end.x - 26, y: end.y + 18))
ctx.addLine(to: end)
ctx.addLine(to: CGPoint(x: end.x - 26, y: end.y - 18))
ctx.strokePath()

let label = "Drag Glide to Applications" as CFString
let font = CTFontCreateWithName("HelveticaNeue-Medium" as CFString, 15, nil)
let attrs: [CFString: Any] = [
    kCTFontAttributeName: font,
    kCTForegroundColorAttributeName: CGColor(gray: 0.4, alpha: 1),
]
let line = CTLineCreateWithAttributedString(
    CFAttributedStringCreate(nil, label, attrs as CFDictionary))
var ascent: CGFloat = 0
let textWidth = CGFloat(CTLineGetTypographicBounds(line, &ascent, nil, nil))
ctx.textPosition = CGPoint(x: (CGFloat(width) - textWidth) / 2, y: 40)
CTLineDraw(line, ctx)

guard let image = ctx.makeImage() else { exit(1) }
let url = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "/tmp/glide-dmg-bg.png")
guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { exit(1) }
CGImageDestinationAddImage(dest, image, nil)
CGImageDestinationFinalize(dest)
