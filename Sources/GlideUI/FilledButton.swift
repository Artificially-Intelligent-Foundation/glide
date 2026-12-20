import AppKit

/// Bright, slightly rounded, dark-contrast primary button.
public final class FilledButton: NSButton {
    /// Visual + behavioural availability. Kept separate from `isEnabled` because
    /// AppKit dims a disabled button's attributed title into invisibility.
    public var isAvailable: Bool = true {
        didSet { restyle() }
    }

    public init(title: String, target: AnyObject?, action: Selector?) {
        super.init(frame: .zero)
        self.title = title
        self.target = target
        self.action = action
        isBordered = false
        bezelStyle = .regularSquare
        wantsLayer = true
        focusRingType = .none
        layer?.cornerRadius = 12
        layer?.cornerCurve = .continuous
        translatesAutoresizingMaskIntoConstraints = false
        restyle()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    public override var intrinsicContentSize: NSSize { NSSize(width: 132, height: 40) }

    public override func mouseDown(with event: NSEvent) {
        guard isAvailable else { return }
        flash(pressed: true)
        super.mouseDown(with: event)
        flash(pressed: false)
    }

    private func restyle() {
        let titleColor: NSColor = isAvailable ? .black : NSColor(white: 0.45, alpha: 1)
        let background: NSColor = isAvailable ? .white : NSColor(white: 0.22, alpha: 1)
        attributedTitle = NSAttributedString(string: title, attributes: [
            .font: Typography.label(14),
            .foregroundColor: titleColor,
        ])
        layer?.backgroundColor = background.cgColor
    }

    private func flash(pressed: Bool) {
        guard let layer else { return }
        let colour = pressed ? NSColor(white: 0.84, alpha: 1) : NSColor.white
        let animation = CABasicAnimation(keyPath: "backgroundColor")
        animation.fromValue = layer.backgroundColor
        animation.toValue = colour.cgColor
        animation.duration = Theme.quick
        layer.add(animation, forKey: "press")
        layer.backgroundColor = colour.cgColor
    }
}

/// Quiet secondary button. Same footprint as `FilledButton` so pairs line up.
public final class GhostButton: NSButton {
    public init(title: String, target: AnyObject?, action: Selector?) {
        super.init(frame: .zero)
        self.title = title
        self.target = target
        self.action = action
        isBordered = false
        wantsLayer = true
        focusRingType = .none
        layer?.cornerRadius = 12
        layer?.cornerCurve = .continuous
        layer?.borderWidth = 1
        layer?.borderColor = Theme.hairline.cgColor
        layer?.backgroundColor = NSColor.clear.cgColor
        attributedTitle = NSAttributedString(string: title, attributes: [
            .font: Typography.label(14),
            .foregroundColor: Theme.text,
        ])
        translatesAutoresizingMaskIntoConstraints = false
        heightAnchor.constraint(equalToConstant: 40).isActive = true
        widthAnchor.constraint(equalToConstant: 132).isActive = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    public override var intrinsicContentSize: NSSize { NSSize(width: 132, height: 40) }
}
