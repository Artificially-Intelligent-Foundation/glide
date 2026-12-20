import AppKit
import CoreGraphics
import GlideCore
import GlideBrain
import GlideCore
import GlideVoice

@MainActor
public final class PillController {
    private let agent: Agent
    private let panel: PillPanel
    private let view: PillView
    private let voice = VoiceController()
    private let size = CGSize(width: 560, height: 48)
    private let collapsedWidth: CGFloat = 96
    private var expanded = true
    private var hovering = false
    private var hoverTimer: Timer?
    private var collapseWork: DispatchWorkItem?
    private var animating = false
    private var steerFlash: DispatchWorkItem?
    private var originSave: DispatchWorkItem?
    private var idleWork: DispatchWorkItem?

    private let store: SettingsStore

    public init(agent: Agent, store: SettingsStore = .shared) {
        self.agent = agent
        self.store = store
        self.panel = PillPanel(size: size)
        self.view = PillView(frame: NSRect(origin: .zero, size: size))
        panel.contentView = view
        panel.onEscape = { [weak self] in
            guard let self else { return }
            if self.agent.isBusy { self.agent.stop() } else { self.hide() }
        }
        NotificationCenter.default.addObserver(forName: NSWindow.didMoveNotification,
                                               object: panel, queue: .main) { [weak self] _ in
            self?.scheduleOriginSave()
        }
        view.onSubmit = { [weak agent] text in agent?.submit(text) }
        view.onMic = { [weak self] in
            guard let self else { return }
            let opening = !self.voice.isActive
            self.voice.toggle()
            if opening { ActivationSound.shared.play() }
        }
        view.onHangUp = { [weak self] in self?.voice.stop() }
        view.onStop = { [weak agent] in agent?.stop() }
        voice.onChange = { [weak self] in self?.applyVoice() }
        voice.onSpeechStarted = { [weak self] in
            guard let self, self.agent.isBusy else { return }
            self.agent.interruptForVoice()
        }
        voice.onUtterance = { [weak self] text in self?.handleUtterance(text) }
    }

    /// Collapse when idle and not hovered; always expand while busy, in a call,
    /// or when the user is pointing at it.
    private func startHoverWatch() {
        guard hoverTimer == nil else { return }
        hoverTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.pollHover() }
        }
    }

    /// Polling instead of mouseEntered/Exited: resizing the window during the
    /// animation fires enter/exit events repeatedly.
    private func pollHover() {
        guard !animating, panel.isVisible else { return }
        let inside = panel.frame.contains(NSEvent.mouseLocation)

        if inside {
            collapseWork?.cancel()
            collapseWork = nil
            if !hovering {
                hovering = true
                updateExpansion()
            }
        } else if expanded, collapseWork == nil {
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.collapseWork = nil
                self.hovering = false
                self.updateExpansion()
            }
            collapseWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
        }
    }

    private func updateExpansion() {
        let wanted = hovering || agent.isBusy || voice.isActive || view.isShowingMessage
        guard wanted != expanded, !animating else { return }
        expanded = wanted
        animating = true
        let width = wanted ? size.width : collapsedWidth
        let current = panel.frame
        let frame = NSRect(x: current.midX - width / 2, y: current.minY,
                           width: width, height: current.height)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = Theme.standard
            context.timingFunction = Theme.curve
            panel.animator().setFrame(frame, display: true)
        } completionHandler: { [weak self] in
            guard let self else { return }
            self.animating = false
            self.updateExpansion()   // catch a hover change that arrived mid-animation
        }
    }

    private func scheduleOriginSave() {
        originSave?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let origin = self.panel.frame.origin
            self.store.update { $0.pillOrigin = [Double(origin.x), Double(origin.y)] }
        }
        originSave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    /// Put the pill back where the user left it, if that spot still exists.
    private func restorePosition() {
        guard let saved = store.settings.pillOrigin, saved.count == 2 else {
            position(); return
        }
        let origin = CGPoint(x: saved[0], y: saved[1])
        let frame = NSRect(origin: origin, size: size)
        let visible = NSScreen.screens.contains { screen in
            screen.visibleFrame.insetBy(dx: 40, dy: 0).intersects(frame)
        }
        if visible { panel.setFrameOrigin(origin) } else { position() }
    }

    public func show() {
        idleWork?.cancel()
        startHoverWatch()
        panel.alphaValue = 1
        restorePosition()
        expanded = true
        if panel.frame.width != size.width {
            let current = panel.frame
            panel.setFrame(NSRect(x: current.midX - size.width / 2, y: current.minY,
                                  width: size.width, height: current.height), display: true)
        }
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        panel.orderFrontRegardless()
        // Key-window state settles on the next runloop turn; focus after that.
        DispatchQueue.main.async { [weak self] in self?.view.focusInput() }
    }

    public func hide() { panel.orderOut(nil) }
    public func toggle() { panel.isVisible ? hide() : show() }

    private func position() {
        let pointer = NSEvent.mouseLocation
        guard let screen = ScreenGeometry.screen(containing: pointer) ?? NSScreen.main else { return }
        panel.setFrame(ScreenGeometry.pillFrame(size: size, on: screen), display: true)
    }

    // MARK: Bridge

    private func handleUtterance(_ text: String) {
        let intent = VoiceSteering.classify(text, agentBusy: agent.isBusy)
        Log.info("voice heard “\(text)” -> \(intent)")
        switch intent {
        case .stop:
            agent.stop()
        case .steer(let directive):
            agent.steer(directive)
        case .request(let request):
            guard !request.isEmpty else { return }
            agent.submit(request)
        }
    }

    func apply(stepMilliseconds: Int) {
        view.setStepMilliseconds(stepMilliseconds)
    }

    func apply(steer: String) {
        view.flashStatus("Steering: \(steer)")
        steerFlash?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, case .acting(let text) = self.agent.state else { return }
            self.view.restoreStatus(text)
        }
        steerFlash = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2, execute: work)
    }

    private func applyVoice() {
        let note: String?
        switch voice.state {
        case .off: note = nil
        case .preparing(let fraction): note = "Preparing voice… \(Int(fraction * 100))%"
        case .listening: note = nil
        case .failed(let message): note = message
        }
        view.updateVoice(active: voice.isActive, note: note,
                         levels: voice.levels, partial: voice.partial)
    }

    func apply(state: RunState) {
        if state.isBusy { idleWork?.cancel() }
        DispatchQueue.main.async { [weak self] in self?.updateExpansion() }
        // An open call stays open: it is how the user barges in and steers.
        view.update(state: state)
        if state.isBusy, !panel.isVisible { show() }
    }

    func apply(intent: String) {
        if case .acting = agent.state { view.update(state: .acting(intent)) }
    }

    /// The pill is the app's only control surface: a run ending must never make
    /// it disappear. Show the outcome, then drop back to the input after a beat.
    func finish() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in self?.updateExpansion() }
        idleWork?.cancel()
        let hold: TimeInterval = {
            if case .failed = agent.state { return 5.0 }
            return 2.4
        }()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.view.update(state: .idle)
            self.view.focusInput()
        }
        idleWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + hold, execute: work)
    }
}
