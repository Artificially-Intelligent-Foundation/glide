import AppKit

final class ReadySlideView: NSView {
    var onFinish: (() -> Void)?

    private let title = Views.label("Welcome to the world's most cost-effective and fastest computer use experience.",
                                    font: Typography.display(34))
    private lazy var button = FilledButton(title: "Let's Go", target: self,
                                           action: #selector(finishTapped))

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)

        title.alignment = .center
        title.maximumNumberOfLines = 4
        title.lineBreakMode = .byWordWrapping
        title.cell?.wraps = true
        title.cell?.isScrollable = false
        title.preferredMaxLayoutWidth = 560

        addSubview(title)
        addSubview(button)

        NSLayoutConstraint.activate([
            title.centerXAnchor.constraint(equalTo: centerXAnchor),
            title.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -34),
            title.widthAnchor.constraint(equalToConstant: 560),

            button.centerXAnchor.constraint(equalTo: centerXAnchor),
            button.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 36),
            button.widthAnchor.constraint(equalToConstant: 132),
            button.heightAnchor.constraint(equalToConstant: 40),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func finishTapped() { onFinish?() }
}
