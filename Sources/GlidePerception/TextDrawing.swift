import CoreGraphics
import CoreText

enum TextDrawing {
    static func draw(_ context: CGContext, _ text: String, at point: CGPoint,
                     size: CGFloat, color: CGColor = CGColor(gray: 1, alpha: 0.9)) {
        let font = CTFontCreateWithName("SFMono-Medium" as CFString, size, nil)
        let attributes: [CFString: Any] = [
            kCTFontAttributeName: font,
            kCTForegroundColorAttributeName: color,
        ]
        guard let attributed = CFAttributedStringCreate(nil, text as CFString,
                                                        attributes as CFDictionary) else { return }
        let line = CTLineCreateWithAttributedString(attributed)
        context.textPosition = point
        CTLineDraw(line, context)
    }

    static func shadowed(_ context: CGContext, _ text: String, at point: CGPoint,
                         size: CGFloat) {
        draw(context, text, at: CGPoint(x: point.x + 1, y: point.y - 1),
             size: size, color: CGColor(gray: 0, alpha: 0.75))
        draw(context, text, at: point, size: size)
    }
}
