import AppKit
import GlideCore

/// Click-through overlay that draws the model's annotations for the user.
/// Windows in this process are excluded from capture, so the model never sees them.
@MainActor
public final class AnnotationOverlay {
    private var windows: [NSWindow] = []
    private var views: [AnnotationView] = []

    public init() {
        AnnotationStore.shared.onChange = { [weak self] in
            Task { @MainActor in self?.refresh() }
        }
    }

    private func ensureWindows() {
        guard windows.isEmpty else { return }
        for screen in NSScreen.screens {
            let window = NSWindow(contentRect: screen.frame, styleMask: [.borderless],
                                  backing: .buffered, defer: false)
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = false
            window.ignoresMouseEvents = true
            window.level = .statusBar + 2
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary,
                                         .ignoresCycle, .stationary]
            window.isReleasedWhenClosed = false

            let view = AnnotationView(frame: NSRect(origin: .zero, size: screen.frame.size))
            window.contentView = view
            window.orderFrontRegardless()
            windows.append(window)
            views.append(view)
        }
    }

    private func refresh() {
        let items = AnnotationStore.shared.items
        if items.isEmpty { return }
        ensureWindows()
        for view in views { view.annotations = items; view.needsDisplay = true }
    }
}

final class AnnotationView: NSView {
    var annotations: [Annotation] = []

    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        guard let screen = window?.screen ?? NSScreen.main else { return }
        let size = bounds.size

        for annotation in annotations {
            let box = annotation.rect
            let rect = NSRect(x: box.left * size.width,
                              y: box.top * size.height,
                              width: (box.right - box.left) * size.width,
                              height: (box.bottom - box.top) * size.height)

            switch annotation.kind {
            case .ring:
                let path = NSBezierPath(ovalIn: rect.insetBy(dx: -6, dy: -6))
                path.lineWidth = 3
                NSColor.controlAccentColor.withAlphaComponent(0.95).setStroke()
                path.stroke()
            case .label:
                drawLabel(annotation.text, above: rect)
            }
        }
        _ = screen
    }

    private func drawLabel(_ text: String, above rect: NSRect) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: Typography.label(13),
            .foregroundColor: NSColor.white,
        ]
        let string = text as NSString
        let textSize = string.size(withAttributes: attributes)
        let padding = NSSize(width: 10, height: 6)
        let width = textSize.width + padding.width * 2
        let height = textSize.height + padding.height * 2
        var origin = NSPoint(x: rect.midX - width / 2, y: rect.minY - height - 10)
        if origin.y < 4 { origin.y = rect.maxY + 10 }

        let bubble = NSRect(x: origin.x, y: origin.y, width: width, height: height)
        let path = NSBezierPath(roundedRect: bubble, xRadius: 8, yRadius: 8)
        NSColor.black.withAlphaComponent(0.82).setFill()
        path.fill()
        NSColor.white.withAlphaComponent(0.18).setStroke()
        path.lineWidth = 1
        path.stroke()

        string.draw(at: NSPoint(x: bubble.minX + padding.width, y: bubble.minY + padding.height),
                    withAttributes: attributes)
    }
}
