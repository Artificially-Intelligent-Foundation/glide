import AppKit
import GlideCore

public final class OnboardingView: NSView {
    public var onContinueWelcome: (() -> Void)?
    public var onContinueModels: (() -> Void)?
    public var onOpenScreen: (() -> Void)?
    public var onOpenAccessibility: (() -> Void)?
    public var onContinuePermissions: (() -> Void)?
    public var onRelaunch: (() -> Void)?
    public var onFinish: (() -> Void)?

    private let welcome = WelcomeSlideView()
    private let models = ModelsSlideView()
    private let permissions = PermissionsSlideView()
    private let ready = ReadySlideView()
    private var current: NSView?

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = Theme.background.cgColor

        welcome.onContinue = { [weak self] in self?.onContinueWelcome?() }
        models.onContinue = { [weak self] in self?.onContinueModels?() }
        permissions.onOpenScreen = { [weak self] in self?.onOpenScreen?() }
        permissions.onOpenAccessibility = { [weak self] in self?.onOpenAccessibility?() }
        permissions.onContinue = { [weak self] in self?.onContinuePermissions?() }
        permissions.onRelaunch = { [weak self] in self?.onRelaunch?() }
        ready.onFinish = { [weak self] in self?.onFinish?() }

        translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 720),
            heightAnchor.constraint(equalToConstant: 520),
        ])

        for slide in [welcome, models, permissions, ready] as [NSView] {
            slide.translatesAutoresizingMaskIntoConstraints = false
            slide.isHidden = true
            addSubview(slide)
            NSLayoutConstraint.activate([
                slide.leadingAnchor.constraint(equalTo: leadingAnchor),
                slide.trailingAnchor.constraint(equalTo: trailingAnchor),
                slide.topAnchor.constraint(equalTo: topAnchor),
                slide.bottomAnchor.constraint(equalTo: bottomAnchor),
            ])
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    public func loadModels(from store: SettingsStore) { models.load(from: store) }
    public func applyModels(to store: SettingsStore) {
        let values = models.values
        store.update { settings in
            settings.llm.baseURL = values.llmBase
            settings.llm.apiKey = values.llmKey
            settings.llm.model = values.llmModel
            settings.jev.baseURL = values.jevBase
            settings.jev.apiKey = values.jevKey
            settings.jev.model = values.jevModel
        }
    }

    public func render(step: OnboardingStep, screenRecording: Bool, accessibility: Bool,
                       animated: Bool) {
        permissions.apply(screenRecording: screenRecording, accessibility: accessibility)

        let next: NSView
        switch step {
        case .welcome: next = welcome
        case .models: next = models
        case .permissions: next = permissions
        case .ready: next = ready
        }
        guard next !== current else { return }

        next.alphaValue = animated ? 0 : 1
        next.isHidden = false
        let previous = current
        current = next

        NSAnimationContext.runAnimationGroup { context in
            context.duration = animated ? Theme.slow : 0
            context.timingFunction = Theme.curve
            next.animator().alphaValue = 1
            previous?.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            guard let self else { return }
            if previous !== self.current { previous?.isHidden = true }
            previous?.alphaValue = 1
        }
    }
}
