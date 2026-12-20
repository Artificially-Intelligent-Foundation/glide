import AppKit

enum Views {
    static func label(_ text: String, font: NSFont, color: NSColor = Theme.text) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = font
        field.textColor = color
        field.backgroundColor = .clear
        field.isBezeled = false
        field.isEditable = false
        field.isSelectable = false
        field.lineBreakMode = .byTruncatingTail
        field.translatesAutoresizingMaskIntoConstraints = false
        return field
    }

    static func field(_ placeholder: String, font: NSFont) -> NSTextField {
        let field = NSTextField()
        field.font = font
        field.textColor = Theme.text
        field.placeholderString = placeholder
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.cell?.usesSingleLineMode = true
        return field
    }

    /// Unstyled field + `FieldBox` wrapper; use this everywhere a text box appears.
    static func fieldBox(_ placeholder: String = "", font: NSFont,
                         secure: Bool = false) -> FieldBox {
        let field: NSTextField = secure ? NSSecureTextField() : NSTextField()
        field.font = font
        field.placeholderString = placeholder
        field.cell?.usesSingleLineMode = true
        field.cell?.isScrollable = true
        return FieldBox(field: field)
    }

    static func lineHeight(_ font: NSFont) -> CGFloat {
        ceil(font.ascender - font.descender)
    }
}
