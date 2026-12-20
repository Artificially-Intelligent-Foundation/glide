import AppKit

final class MicButton: NSButton {
    var onTap: (() -> Void)?
    private var active = false

    init() {
        super.init(frame: .zero)
        isBordered = false
        wantsLayer = true
        focusRingType = .none
        imagePosition = .imageOnly
        target = self
        action = #selector(tapped)
        translatesAutoresizingMaskIntoConstraints = false
        apply(active: false)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func tapped() { onTap?() }

    func apply(active: Bool) {
        self.active = active
        let name = active ? "waveform" : "mic.fill"
        let symbol = NSImage(systemSymbolName: name, accessibilityDescription: active ? "Stop voice" : "Voice")
        symbol?.isTemplate = true
        image = symbol
        contentTintColor = active ? .white : Theme.secondary
        toolTip = active ? "Listening" : "Talk"
    }
}
