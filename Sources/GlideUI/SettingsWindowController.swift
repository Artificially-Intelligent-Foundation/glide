import AppKit
import GlideCore

@MainActor
public final class SettingsWindowController {
    private var window: NSWindow?
    private let store: SettingsStore

    public init(store: SettingsStore = .shared) {
        self.store = store
    }

    public func show() {
        if let window {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 460, height: 800),
                              styleMask: [.titled, .closable],
                              backing: .buffered, defer: false)
        window.title = "Settings"
        window.isReleasedWhenClosed = false
        window.backgroundColor = Theme.background
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = SettingsView(store: store)
        window.setContentSize(NSSize(width: 460, height: 800))
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.window = window
    }
}
