import AppKit
import GlideCore

public final class OnboardingWindow: NSWindow {
    public init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 720, height: 520),
                   styleMask: [.titled, .fullSizeContentView, .closable],
                   backing: .buffered, defer: false)
        title = Brand.name
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        backgroundColor = Theme.background
        appearance = NSAppearance(named: .darkAqua)
        standardWindowButton(.closeButton)?.isHidden = true
        standardWindowButton(.miniaturizeButton)?.isHidden = true
        standardWindowButton(.zoomButton)?.isHidden = true
        contentMinSize = NSSize(width: 720, height: 520)
        contentMaxSize = NSSize(width: 720, height: 520)
        setContentSize(NSSize(width: 720, height: 520))
        center()
    }

    public override var canBecomeKey: Bool { true }
}
