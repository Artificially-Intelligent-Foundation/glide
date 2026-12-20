import AppKit
import ApplicationServices
import GlideBrain
import GlideCore
import GlideUI
import GlidePerception
import GlideVoice

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = SettingsStore.shared

    private var agent: Agent?
    private var pill: PillController?
    private var cursor: AgentCursorController?
    private var bridge: AgentUIBridge?
    private var hotKey: GlobalHotKey?
    private var stopHotKey: GlobalHotKey?
    private var onboarding: OnboardingController?
    private var settingsWindow: SettingsWindowController?
    private var statusItem: NSStatusItem?
    private var annotations: AnnotationOverlay?

    func applicationDidFinishLaunching(_ notification: Notification) {
        FontLoader.register()
        IconDetector.shared.warmUp()
        MainMenu.install()

        let agent = Agent(settings: store)
        let cursor = AgentCursorController()
        let pill = PillController(agent: agent)
        self.agent = agent
        self.cursor = cursor
        self.pill = pill
        self.bridge = AgentUIBridge(agent: agent, pill: pill, cursor: cursor)

        Log.info("Glide \(Brand.version) starting (onboarding: \(store.settings.onboardingDone))")
        annotations = AnnotationOverlay()
        // Never touch ScreenCaptureKit before the user has granted Screen Recording:
        // SCShareableContent itself raises the system prompt.
        if Permissions.hasScreenRecording { ScreenWatcher.shared.start() }
        buildStatusItem()
        hotKey = GlobalHotKey { [weak self] in self?.pill?.toggle() }
        stopHotKey = GlobalHotKey(keyCode: GlobalHotKey.stopChord.keyCode,
                                  modifiers: GlobalHotKey.stopChord.modifiers) { [weak self] in
            self?.agent?.stop()
        }

        if store.settings.onboardingDone {
            pill.show()
        } else {
            let onboarding = OnboardingController(store: store)
            onboarding.onFinish = { [weak self] in
                guard let self else { return }
                self.store.settings.onboardingDone = true
                self.store.persist()
                self.onboarding = nil
                self.pill?.show()
            }
            self.onboarding = onboarding
            onboarding.show()
        }
        FileLog.shared.isEnabled = store.settings.fileLogging
        Log.event("diag", "accessibility=\(Permissions.hasAccessibility) screen=\(Permissions.hasScreenRecording) secureInput=\(Permissions.hasSecureInput) pid=\(ProcessInfo.processInfo.processIdentifier)")
        if Permissions.hasSecureInput {
            Log.warn("secure keyboard entry is on system-wide — synthetic typing will be blocked "
                     + "until the app that enabled it (often Terminal after a password prompt) quits")
        }
        Log.info("Glide ready (menu: \(NSApp.mainMenu?.items.count ?? 0) sections, llmKey: \(!store.settings.llm.apiKey.isEmpty), jevKey: \(!store.settings.jev.apiKey.isEmpty))")
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKey?.invalidate()
        stopHotKey?.invalidate()
    }

    private func buildStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "circle.dashed",
                                     accessibilityDescription: Brand.name)
        item.button?.image?.isTemplate = true

        let menu = NSMenu()
        menu.addItem(withTitle: "Open  ⌥Space", action: #selector(openPill), keyEquivalent: "")
        menu.addItem(withTitle: "Stop  ⌥⌘.", action: #selector(stopAgent), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)),
                     keyEquivalent: "q")
        for menuItem in menu.items { menuItem.target = menuItem.action == #selector(NSApplication.terminate(_:)) ? nil : self }
        item.menu = menu
        statusItem = item
    }

    @objc private func openPill() { pill?.toggle() }
    @objc private func stopAgent() { agent?.stop() }
    @objc private func openSettings() {
        if settingsWindow == nil { settingsWindow = SettingsWindowController(store: store) }
        settingsWindow?.show()
    }
}
