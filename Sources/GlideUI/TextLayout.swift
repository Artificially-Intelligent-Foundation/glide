import AppKit

/// NSTextField aligns glyphs to the top of its frame, so a centred *frame* still
/// looks low. These helpers centre the cap-height box instead.
enum TextLayout {
    static func height(_ font: NSFont) -> CGFloat {
        ceil(font.ascender - font.descender)
    }

    static func topOffset(in height: CGFloat, font: NSFont) -> CGFloat {
        height / 2 - font.ascender + font.capHeight / 2
    }

    static func rect(in bounds: CGRect, font: NSFont, flipped: Bool,
                     nudge: CGFloat = 0) -> CGRect {
        let lineHeight = height(font)
        let top = topOffset(in: bounds.height, font: font) + (flipped ? nudge : -nudge)
        let y = flipped ? bounds.minY + top : bounds.maxY - top - lineHeight
        return CGRect(x: bounds.minX, y: y, width: bounds.width, height: lineHeight)
    }
}
