import AppKit

/// Round icon button used for the call controls inside the pill.
final class IconButton: NSButton {
    private let onTap: () -> Void

    init(symbol: String, tint: NSColor, diameter: CGFloat = 24,
         background: NSColor? = nil, onTap: @escaping () -> Void) {
        self.onTap = onTap
        super.init(frame: .zero)

        isBordered = false
        wantsLayer = true
        focusRingType = .none
        bezelStyle = .regularSquare
        target = self
        action = #selector(tapped)
        translatesAutoresizingMaskIntoConstraints = true

        layer?.cornerRadius = diameter / 2
        layer?.cornerCurve = .continuous
        layer?.backgroundColor = background?.cgColor

        let configuration = NSImage.SymbolConfiguration(pointSize: diameter * 0.46, weight: .bold)
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration)
        image?.isTemplate = true
        self.image = image
        contentTintColor = tint
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func tapped() { onTap() }
}
