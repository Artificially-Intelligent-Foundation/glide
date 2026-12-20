import AppKit
import CoreGraphics

@MainActor
public final class AgentCursorController {
    private var windows: [AgentCursorWindow] = []
    private var views: [AgentCursorView] = []

    public init() {}

    public func show() {
        guard windows.isEmpty else { return }
        for screen in NSScreen.screens {
            let window = AgentCursorWindow(screen: screen)
            let view = AgentCursorView(frame: NSRect(origin: .zero, size: screen.frame.size))
            window.contentView = view
            window.orderFrontRegardless()
            windows.append(window)
            views.append(view)
        }
    }

    public func hide() {
        for window in windows { window.orderOut(nil) }
        windows.removeAll(); views.removeAll()
    }

    public func move(toCG point: CGPoint, click: Bool = false, animated: Bool = true) {
        let appKit = ScreenGeometry.appKitPoint(fromCG: point)
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(appKit) }),
              let index = windows.firstIndex(where: { $0.frame == screen.frame })
        else { return }
        let view = views[index]
        let local = CGPoint(x: appKit.x - screen.frame.minX, y: appKit.y - screen.frame.minY)
        view.setVisible(true)
        view.move(to: local, animated: animated)
        if click { view.pulse(at: local) }
    }

    public func hideCursor() {
        for view in views { view.setVisible(false) }
    }
}
