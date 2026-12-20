import AppKit

/// Rounded dark field with a vertically centred, inset text field.
/// NSTextField top-aligns its text, so the inner field's height is the line
/// height rather than the box height.
public final class FieldBox: NSView {
    public let field: NSTextField
    private let inset: CGFloat = 10

    public init(field: NSTextField, height: CGFloat = 28) {
        self.field = field
        super.init(frame: .zero)

        wantsLayer = true
        layer?.cornerRadius = 8
        layer?.cornerCurve = .continuous
        layer?.backgroundColor = Theme.surface.cgColor
        layer?.borderWidth = 1
        layer?.borderColor = Theme.hairline.cgColor

        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.textColor = Theme.text
        field.appearance = NSAppearance(named: .darkAqua)
        field.translatesAutoresizingMaskIntoConstraints = true
        addSubview(field)

        translatesAutoresizingMaskIntoConstraints = false
        heightAnchor.constraint(equalToConstant: height).isActive = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    public override var isFlipped: Bool { true }

    public override func layout() {
        super.layout()
        guard let font = field.font else { return }
        field.frame = TextLayout.rect(in: CGRect(x: inset, y: 0,
                                                 width: max(0, bounds.width - inset * 2),
                                                 height: bounds.height),
                                      font: font, flipped: true)
    }

    public var text: String {
        get { field.stringValue }
        set { field.stringValue = newValue }
    }
}
