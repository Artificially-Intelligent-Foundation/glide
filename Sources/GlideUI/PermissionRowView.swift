import AppKit

final class PermissionRowView: NSView {
    var onOpen: (() -> Void)?

    private let dot = CALayer()
    private let titleLabel: NSTextField
    private let stateLabel: NSTextField
    private lazy var button = GhostButton(title: "Open Settings", target: self,
                                          action: #selector(openTapped))
    private var granted = false

    init(title: String) {
        titleLabel = Views.label(title, font: Typography.body(15))
        stateLabel = Views.label("On", font: Typography.label(12), color: Theme.secondary)
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 14
        layer?.cornerCurve = .continuous
        layer?.backgroundColor = Theme.surface.withAlphaComponent(0.7).cgColor
        layer?.borderWidth = 1
        layer?.borderColor = Theme.hairline.cgColor

        dot.cornerRadius = 4
        dot.actions = ["backgroundColor": NSNull()]
        layer?.addSublayer(dot)

        addSubview(titleLabel)
        addSubview(stateLabel)
        addSubview(button)
        translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 56),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 42),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            button.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            button.centerYAnchor.constraint(equalTo: centerYAnchor),
            stateLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            stateLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        apply(granted: false)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        dot.frame = CGRect(x: 18, y: bounds.midY - 4, width: 8, height: 8)
        CATransaction.commit()
    }

    @objc private func openTapped() { onOpen?() }

    func apply(granted: Bool) {
        self.granted = granted
        stateLabel.isHidden = !granted
        button.isHidden = granted
        let color = granted ? NSColor.white : Theme.secondary.withAlphaComponent(0.35)
        CATransaction.begin()
        CATransaction.setAnimationDuration(Theme.standard)
        dot.backgroundColor = color.cgColor
        CATransaction.commit()
    }
}
