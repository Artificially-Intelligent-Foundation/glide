import AppKit

/// Compact outlined button for inline actions such as a connection test.
final class SmallButton: NSButton {
    init(title: String, onTap: @escaping () -> Void) {
        self.onTap = onTap
        super.init(frame: .zero)
        self.title = title
        isBordered = false
        wantsLayer = true
        focusRingType = .none
        layer?.cornerRadius = 7
        layer?.cornerCurve = .continuous
        layer?.borderWidth = 1
        layer?.borderColor = Theme.hairline.cgColor
        attributedTitle = NSAttributedString(string: title, attributes: [
            .font: Typography.label(11),
            .foregroundColor: Theme.text,
        ])
        target = self
        action = #selector(tapped)
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: 64).isActive = true
        heightAnchor.constraint(equalToConstant: 24).isActive = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private let onTap: () -> Void

    @objc private func tapped() { onTap() }

    func setBusy(_ busy: Bool) {
        isEnabled = !busy
        alphaValue = busy ? 0.5 : 1
    }
}
