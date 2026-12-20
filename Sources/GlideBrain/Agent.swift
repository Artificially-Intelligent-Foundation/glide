import CoreGraphics
import Foundation
import GlideAction
import GlideCore
import GlidePerception
import GlideTransport

@MainActor
public final class Agent {
    public internal(set) var state: RunState = .idle {
        didSet { observer?.agentDidChange(state) }
    }
    public weak var observer: AgentObserver?

    let settings: SettingsStore
    let builder: ObservationBuilder
    let accessibility: AccessibilityService
    let input: InputController
    let executor: ActionExecutor

    var runTask: Task<Void, Never>?
    var monitorTask: Task<Void, Never>?
    var isRunning = false
    var cancelled = false
    var steer: String?
    var pendingSteer: String?
    var steerAge = 0
    var interruptRequested = false
    var pendingReplan: [String]?

    public init(settings: SettingsStore = .shared) {
        self.settings = settings
        self.builder = ObservationBuilder()
        self.accessibility = AccessibilityService()
        self.input = InputController()
        self.executor = ActionExecutor(input: input, accessibility: accessibility)
    }

    public var isBusy: Bool { isRunning }

    public func submit(_ request: String) {
        let trimmed = request.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isRunning else { return }

        Log.info("run start: \(trimmed)")
        Log.event("run", "start pid=\(ProcessInfo.processInfo.processIdentifier)")
        isRunning = true
        cancelled = false
        interruptRequested = false
        steer = nil
        pendingSteer = nil
        steerAge = 0
        input.releaseAll()

        runTask = Task { [weak self] in
            guard let self else { return }
            await self.run(trimmed)
        }
    }

    /// Barge-in: the user started talking, so stop acting and listen.
    public func interruptForVoice() {
        guard isRunning, !interruptRequested else { return }
        interruptRequested = true
        input.releaseAll()
        state = .thinking
    }

    /// Applied at the next step boundary as a hard override for Jev.
    public func steer(_ directive: String) {
        guard isRunning else { return }
        pendingSteer = directive
        steerAge = 0
        interruptRequested = true
        observer?.agentDidReceiveSteer(directive)
    }

    public func stop() {
        guard isRunning else { return }
        cancelled = true
        runTask?.cancel()
        monitorTask?.cancel()
        monitorTask = nil
        input.releaseAll()
        finish("Stopped.", failed: false)
    }

    func finish(_ message: String, failed: Bool) {
        guard isRunning else { return }
        isRunning = false
        cancelled = true
        monitorTask?.cancel()
        monitorTask = nil
        input.releaseAll()
        if failed { Log.error("run failed: \(message)") } else { Log.info("run finished: \(message)") }
        state = failed ? .failed(message) : .finished(message)
        observer?.agentDidFinish()
    }
}
