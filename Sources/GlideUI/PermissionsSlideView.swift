import AppKit

final class PermissionsSlideView: NSView {
    var onOpenScreen: (() -> Void)?
    var onOpenAccessibility: (() -> Void)?
    var onContinue: (() -> Void)?
    var onRelaunch: (() -> Void)?

    private let title = Views.label("Permissions", font: Typography.display(30))
    private let screenRow = PermissionRowView(title: "Screen Recording")
    private let axRow = PermissionRowView(title: "Accessibility")
    private lazy var button = FilledButton(title: "Continue", target: self,
                                           action: #selector(continueTapped))
    private lazy var relaunch = GhostButton(title: "Relaunch", target: self,
                                            action: #selector(relaunchTapped))

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        addSubview(title)
        addSubview(screenRow)
        addSubview(axRow)
        addSubview(button)
        addSubview(relaunch)

        screenRow.onOpen = { [weak self] in self?.onOpenScreen?() }
        axRow.onOpen = { [weak self] in self?.onOpenAccessibility?() }

        NSLayoutConstraint.activate([
            title.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 38),
            title.topAnchor.constraint(equalTo: topAnchor, constant: 46),

            screenRow.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 38),
            screenRow.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -38),
            screenRow.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 28),

            axRow.leadingAnchor.constraint(equalTo: screenRow.leadingAnchor),
            axRow.trailingAnchor.constraint(equalTo: screenRow.trailingAnchor),
            axRow.topAnchor.constraint(equalTo: screenRow.bottomAnchor, constant: 12),

            button.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -38),
            button.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -38),
            button.widthAnchor.constraint(equalToConstant: 132),
            button.heightAnchor.constraint(equalToConstant: 40),

            relaunch.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 38),
            relaunch.centerYAnchor.constraint(equalTo: button.centerYAnchor),
            relaunch.widthAnchor.constraint(equalToConstant: 132),
            relaunch.heightAnchor.constraint(equalToConstant: 40),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func continueTapped() { onContinue?() }
    @objc private func relaunchTapped() { onRelaunch?() }

    func apply(screenRecording: Bool, accessibility: Bool) {
        screenRow.apply(granted: screenRecording)
        axRow.apply(granted: accessibility)
        button.isAvailable = screenRecording && accessibility
    }
}
