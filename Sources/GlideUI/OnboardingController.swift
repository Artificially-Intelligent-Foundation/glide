import AppKit
import GlideCore
import GlidePerception

@MainActor
public final class OnboardingController {
    private let window: OnboardingWindow
    private let view: OnboardingView
    private let store: SettingsStore
    private var pollTimer: Timer?
    private var step: OnboardingStep

    public var onFinish: (() -> Void)?

    public init(store: SettingsStore = .shared) {
        self.store = store
        // Resume where the last attempt stopped — a Screen Recording grant forces
        // a relaunch, and the user should land back on the permission screen.
        let saved = OnboardingStep(rawValue: store.settings.onboardingStep) ?? .welcome
        self.step = saved

        window = OnboardingWindow()
        view = OnboardingView(frame: NSRect(x: 0, y: 0, width: 720, height: 520))
        view.frame = NSRect(x: 0, y: 0, width: 720, height: 520)
        view.autoresizingMask = [.width, .height]
        window.contentView = view
        window.setContentSize(NSSize(width: 720, height: 520))

        view.loadModels(from: store)
        view.onContinueWelcome = { [weak self] in self?.advance() }
        view.onContinueModels = { [weak self] in self?.advance() }
        view.onContinuePermissions = { [weak self] in self?.advance() }
        view.onRelaunch = { RelaunchService.restart() }
        view.onOpenScreen = {
            Permissions.openScreenRecordingSettings()
            Permissions.requestScreenRecording()
        }
        view.onOpenAccessibility = {
            Permissions.openAccessibilitySettings()
            Permissions.requestAccessibility()
        }
        view.onFinish = { [weak self] in self?.finish() }

        render(animated: false)
    }

    // MARK: Presentation

    public func show() {
        NSApp.activate(ignoringOtherApps: true)
        window.setContentSize(NSSize(width: 720, height: 520))
        window.center()
        window.orderFrontRegardless()
        window.makeKey()
        if step != .welcome { startPolling() }
        Log.info("onboarding window \(window.frame) resumed at \(step)")
    }

    // MARK: Flow

    public func advance() {
        switch step {
        case .welcome:
            setStep(.models)

        case .models:
            view.applyModels(to: store)
            setStep(.permissions)
            startPolling()

        case .permissions:
            guard Permissions.hasScreenRecording, Permissions.hasAccessibility else { return }
            stopPolling()
            setStep(.ready)

        case .ready:
            finish()
        }
    }

    public func reloadModels() {
        view.loadModels(from: store)
    }

    private func finish() {
        stopPolling()
        store.update { settings in
            settings.onboardingDone = true
            settings.onboardingStep = OnboardingStep.ready.rawValue
        }
        window.orderOut(nil)
        if Permissions.hasScreenRecording { ScreenWatcher.shared.start() }
        onFinish?()
    }

    private func setStep(_ next: OnboardingStep) {
        step = next
        store.update { $0.onboardingStep = next.rawValue }
        if next == .models { view.loadModels(from: store) }
        render(animated: true)
    }

    private func render(animated: Bool) {
        view.render(step: step,
                    screenRecording: Permissions.hasScreenRecording,
                    accessibility: Permissions.hasAccessibility,
                    animated: animated)
    }

    // MARK: Polling

    private func startPolling() {
        guard pollTimer == nil else { return }
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.render(animated: false) }
        }
    }

    private func stopPolling() {
        pollTimer?.invalidate()
        pollTimer = nil
    }
}
