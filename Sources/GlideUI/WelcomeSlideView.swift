import AppKit

final class WelcomeSlideView: NSView {
    var onContinue: (() -> Void)?
    private let metal = LiquidMetalView()
    private let title = Views.label("Welcome to Glide", font: Typography.display(46))
    private lazy var button = FilledButton(title: "Continue", target: self,
                                           action: #selector(continueTapped))

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        addSubview(metal)
        addSubview(title)
        addSubview(button)

        title.alignment = .center
        title.shadow = {
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.55)
            shadow.shadowBlurRadius = 18
            shadow.shadowOffset = NSSize(width: 0, height: -4)
            return shadow
        }()

        NSLayoutConstraint.activate([
            metal.leadingAnchor.constraint(equalTo: leadingAnchor),
            metal.trailingAnchor.constraint(equalTo: trailingAnchor),
            metal.topAnchor.constraint(equalTo: topAnchor),
            metal.bottomAnchor.constraint(equalTo: bottomAnchor),

            title.centerXAnchor.constraint(equalTo: centerXAnchor),
            title.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -34),
            title.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 24),

            button.centerXAnchor.constraint(equalTo: centerXAnchor),
            button.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 46),
            button.widthAnchor.constraint(equalToConstant: 132),
            button.heightAnchor.constraint(equalToConstant: 40),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func continueTapped() { onContinue?() }
}
