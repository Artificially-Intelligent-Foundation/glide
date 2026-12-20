import AppKit
import GlideCore

/// The one control the user touches: a capsule under the notch.
///
/// Three states share one layout driver:
///   text  — [dot] [field ................] [mic]
///   busy  — [dot] [status ...............] [stop]
///   voice — [dot] [wave] [transcript ....] [hang up] [stop]
public final class PillView: NSView, NSTextFieldDelegate {
    public var onSubmit: ((String) -> Void)?
    public var onMic: (() -> Void)?
    public var onHangUp: (() -> Void)?
    public var onStop: (() -> Void)?
    public var onHover: ((Bool) -> Void)?

    private enum Mode { case text, busy, voice, message }

    private let background = CALayer()
    private let dot = CALayer()
    private let input = Views.field("Ask me to do anything", font: Typography.body(15))
    private let status = Views.label("", font: Typography.body(15))
    private let wave = WaveformView()
    private let transcript = Views.label("", font: Typography.body(14), color: Theme.secondary)
    private let transcriptClip = NSView()
    private let message = Views.label("", font: Typography.body(15))
    private let mic: MicButton
    private let hangUp: IconButton
    private let stop: IconButton

    private var mode: Mode = .text
    private var voiceNote: String?
    private var busy = false
    private var stepMilliseconds: Int?
    private var voiceOn = false
    private var terminal: String?
    private var busyDescription: String?
    private var tracking: NSTrackingArea?
    private var transcriptText = ""
    private var caretTimer: Timer?
    private var caretVisible = true

    // Marquee state for text wider than the pill
    private var marqueeTimer: Timer?
    private var marqueeView: NSTextField?
    private var marqueeBaseX: CGFloat = 0
    private var marqueeOverflow: CGFloat = 0
    private var marqueeOffset: CGFloat = 0

    private var isCollapsed: Bool { bounds.width < 200 }
    private var wasCollapsed = false

    /// True while a run result is on screen, so the pill should not collapse.
    public var isShowingMessage: Bool { mode == .message }

    private let inset: CGFloat = 18
    private let iconSize: CGFloat = 24

    public override init(frame frameRect: NSRect) {
        mic = MicButton()
        hangUp = IconButton(symbol: "phone.down.fill", tint: Theme.text) {}
        stop = IconButton(symbol: "stop.fill", tint: .white,
                          background: NSColor.systemRed.withAlphaComponent(0.92)) {}
        super.init(frame: frameRect)

        wantsLayer = true
        layer?.masksToBounds = false
        build()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    public override var isFlipped: Bool { true }

    private func build() {
        background.backgroundColor = Theme.background.withAlphaComponent(0.94).cgColor
        background.cornerRadius = 20
        background.cornerCurve = .continuous
        background.borderWidth = 1
        background.borderColor = Theme.hairline.cgColor
        background.actions = ["bounds": NSNull(), "position": NSNull(), "backgroundColor": NSNull()]
        layer?.addSublayer(background)

        dot.backgroundColor = Theme.secondary.cgColor
        dot.actions = ["position": NSNull(), "bounds": NSNull(), "backgroundColor": NSNull()]
        layer?.addSublayer(dot)

        input.delegate = self
        input.target = self
        input.action = #selector(commit)

        mic.onTap = { [weak self] in self?.onMic?() }
        hangUp.target = self
        hangUp.action = #selector(hangUpTapped)
        stop.target = self
        stop.action = #selector(stopTapped)

        wave.isHidden = true
        transcript.isHidden = false
        status.isHidden = true
        hangUp.isHidden = true
        stop.isHidden = true
        message.isHidden = true

        transcriptClip.wantsLayer = true
        transcriptClip.layer?.masksToBounds = true
        transcriptClip.translatesAutoresizingMaskIntoConstraints = true
        transcriptClip.isHidden = true
        addSubview(transcriptClip)
        transcriptClip.addSubview(transcript)

        for view in [input, status, wave, transcript, message, mic, hangUp, stop] {
            view.translatesAutoresizingMaskIntoConstraints = true
            if view !== transcript { addSubview(view) }
        }
    }

    public override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: bounds,
                                  options: [.mouseEnteredAndExited, .activeAlways,
                                            .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }

    public override func mouseEntered(with event: NSEvent) { onHover?(true) }
    public override func mouseExited(with event: NSEvent) { onHover?(false) }

    // MARK: State

    public func update(state: RunState) {
        busy = state.isBusy
        switch state {
        case .finished(let text), .failed(let text):
            terminal = text
            message.stringValue = text
            message.textColor = { if case .failed = state { return NSColor.systemRed }
                                  return Theme.text }()
        case .idle:
            terminal = nil
            input.stringValue = ""
        case .thinking, .acting:
            terminal = nil
            busyDescription = statusText(for: state)
            if case .acting = state, let stepMilliseconds {
                status.stringValue = "\(busyDescription ?? "")  ·  \(stepMilliseconds) ms"
            } else {
                status.stringValue = busyDescription ?? ""
            }
        }
        syncMode()
    }

    public func updateVoice(active: Bool, note: String?, levels: [CGFloat], partial text: String) {
        voiceNote = note
        wave.update(levels)
        transcriptText = (active && note?.isEmpty == false) ? (note ?? "") : text
        voiceOn = active
        wave.setActive(active)
        updateCaret(active: active)
        refreshTranscript()
        if !active { input.stringValue = "" }
        syncMode()
    }

    /// A blinking caret rides at the end of the live transcript.
    private func updateCaret(active: Bool) {
        guard active else {
            caretTimer?.invalidate()
            caretTimer = nil
            caretVisible = false
            return
        }
        guard caretTimer == nil else { return }
        caretVisible = true
        caretTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.caretVisible.toggle()
            self.refreshTranscript()
        }
    }

    private func refreshTranscript() {
        transcript.stringValue = transcriptText + (caretVisible ? "▍" : "")
        needsLayout = true
    }

    /// A running agent owns the pill; otherwise an open call does.
    private func syncMode() {
        if busy {
            mode = .busy
        } else if terminal != nil {
            mode = .message
        } else {
            mode = voiceOn ? .voice : .text
        }
        applyVisibility()
        needsLayout = true
    }

    private func applyVisibility() {
        let show: [NSView] = [
            mode == .text ? input : nil,
            mode == .text ? mic : nil,
            mode == .busy ? status : nil,
            (mode == .busy || mode == .voice) ? stop : nil,
            mode == .voice ? wave : nil,
            mode == .voice ? hangUp : nil,
            (mode == .voice && !transcript.stringValue.isEmpty) ? transcriptClip : nil,
            mode == .message ? message : nil,
        ].compactMap { $0 }

        let all: [NSView] = [input, mic, status, stop, wave, hangUp, transcriptClip, message]
        NSAnimationContext.runAnimationGroup { context in
            context.duration = Theme.quick
            context.timingFunction = Theme.curve
            for view in all {
                if show.contains(view) {
                    view.isHidden = false
                    view.animator().alphaValue = 1
                } else {
                    view.animator().alphaValue = 0
                }
            }
        } completionHandler: { [weak self] in
            guard let self else { return }
            let current = self.visibleViews()
            for view in all where !current.contains(view) && view.alphaValue == 0 {
                view.isHidden = true
            }
        }
    }

    private func visibleViews() -> [NSView] {
        [
            mode == .text ? input : nil,
            mode == .text ? mic : nil,
            mode == .busy ? status : nil,
            (mode == .busy || mode == .voice) ? stop : nil,
            mode == .voice ? wave : nil,
            mode == .voice ? hangUp : nil,
            (mode == .voice && !transcript.stringValue.isEmpty) ? transcriptClip : nil,
            mode == .message ? message : nil,
        ].compactMap { $0 }
    }

    private func statusText(for state: RunState) -> String {
        switch state {
        case .thinking: return "Thinking"
        case .acting(let text): return text
        case .finished(let text): return text
        case .failed(let text): return text
        case .idle: return ""
        }
    }

    // MARK: Layout

    public override func layout() {
        super.layout()
        let height = bounds.height

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        background.frame = bounds
        CATransaction.commit()

        CATransaction.begin()
        CATransaction.setAnimationDuration(Theme.quick)
        dot.frame = CGRect(x: inset, y: (height - 8) / 2, width: 8, height: 8)
        dot.cornerRadius = 4
        dot.backgroundColor = (mode == .text ? Theme.secondary : NSColor.white).cgColor
        CATransaction.commit()

        let textX = inset + 20
        let iconY = (height - iconSize) / 2

        stop.frame = CGRect(x: bounds.width - inset - iconSize, y: iconY,
                            width: iconSize, height: iconSize)
        hangUp.frame = CGRect(x: bounds.width - inset - iconSize * 2 - 8, y: iconY,
                              width: iconSize, height: iconSize)
        mic.frame = CGRect(x: bounds.width - inset - iconSize, y: iconY,
                           width: iconSize, height: iconSize)

        let trailing: CGFloat
        switch mode {
        case .text:    trailing = inset + iconSize + 14
        case .busy:    trailing = inset + iconSize + 14
        case .voice:   trailing = inset + iconSize * 2 + 22
        case .message: trailing = inset + 14
        }
        let contentWidth = max(0, bounds.width - textX - trailing)
        let textRect = TextLayout.rect(
            in: CGRect(x: textX, y: 0, width: contentWidth, height: height),
            font: Typography.body(15), flipped: true, nudge: 1.0)

        input.frame = textRect
        status.frame = textRect
        message.frame = textRect

        if isCollapsed {
            // Collapsed: the dot and the microphone, centred as a pair.
            input.isHidden = true
            mic.isHidden = false
            mic.alphaValue = 1
            let dotSize: CGFloat = 8
            let gap: CGFloat = 12
            let total = dotSize + gap + iconSize
            let originX = (bounds.width - total) / 2
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            dot.frame = CGRect(x: originX, y: (height - dotSize) / 2, width: dotSize, height: dotSize)
            CATransaction.commit()
            mic.frame = CGRect(x: originX + dotSize + gap, y: iconY,
                               width: iconSize, height: iconSize)
            stopMarquee()
            wasCollapsed = true
            return
        }
        if wasCollapsed {
            wasCollapsed = false
            applyVisibility()
        }

        if mode == .voice {
            let waveWidth = min(168, contentWidth * 0.45)
            wave.frame = CGRect(x: textX, y: height * 0.18, width: waveWidth, height: height * 0.64)
            let textStart = textX + waveWidth + 14
            let transcriptRect = CGRect(x: textStart, y: textRect.minY,
                                        width: max(0, bounds.width - textStart - trailing),
                                        height: textRect.height)
            transcriptClip.frame = transcriptRect
            layoutMarquee(in: transcriptClip, baseX: 0, baseY: 0)
            return
        }

        layoutMarquee(in: self, baseX: textRect.minX, baseY: textRect.minY)
    }

    // MARK: Marquee

    private func layoutMarquee(in container: NSView, baseX: CGFloat, baseY: CGFloat) {
        let candidate: NSTextField?
        switch mode {
        case .busy: candidate = status
        case .message: candidate = message
        case .voice: candidate = transcript
        default: candidate = nil
        }
        let width = container.bounds.width
        let height = container.bounds.height
        guard let view = candidate, !view.stringValue.isEmpty, width > 0 else {
            stopMarquee()
            return
        }
        view.frame = CGRect(x: baseX, y: baseY, width: max(width, 10), height: height)

        let natural = (view.stringValue as NSString)
            .size(withAttributes: [.font: view.font ?? Typography.body(15)]).width
        guard natural > width + 8 else {
            stopMarquee()
            view.frame = CGRect(x: baseX, y: baseY, width: width, height: height)
            return
        }

        marqueeView = view
        marqueeBaseX = baseX
        marqueeOverflow = natural - width
        view.frame = CGRect(x: baseX, y: baseY, width: natural, height: height)
        startMarquee()
    }

    private func startMarquee() {
        guard marqueeTimer == nil, marqueeView != nil else { return }
        marqueeOffset = 0
        marqueeTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.tickMarquee()
        }
    }

    private func tickMarquee() {
        guard let view = marqueeView else { return }
        marqueeOffset += 0.7          // ~42 pt per second
        let cycle = marqueeOverflow + 40
        if marqueeOffset > cycle { marqueeOffset = 0 }
        view.frame.origin.x = marqueeBaseX - min(marqueeOffset, marqueeOverflow + 1)
    }

    private func stopMarquee() {
        marqueeTimer?.invalidate()
        marqueeTimer = nil
        marqueeView = nil
        marqueeOffset = 0
    }

    // MARK: Actions

    public func setStepMilliseconds(_ milliseconds: Int) {
        stepMilliseconds = milliseconds
        guard mode == .busy, let base = busyDescription else { return }
        status.stringValue = "\(base)  ·  \(milliseconds) ms"
    }

    /// Momentary override in the busy state, e.g. "Steering: close the dialog".
    public func flashStatus(_ text: String) {
        guard mode == .busy else { return }
        status.stringValue = text
    }

    public func restoreStatus(_ text: String) {
        guard mode == .busy else { return }
        status.stringValue = text
    }

    /// Dragging the capsule moves the panel. Controls keep their own drags.
    public override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }

    /// The text field covers most of the pill, so give the drag back to the
    /// capsule: the whole thing when collapsed, the left handle when expanded.
    public override func hitTest(_ point: NSPoint) -> NSView? {
        let local = superview.map { convert(point, from: $0) } ?? point
        for button in [mic, stop, hangUp] as [NSView] where !button.isHidden
            && button.frame.contains(local) {
            return button
        }
        if isCollapsed { return self }
        let handle: CGFloat = isShowingMessage || busy ? 34 : 40
        if local.x < handle { return self }
        return super.hitTest(point)
    }

    public func focusInput() {
        window?.makeFirstResponder(input)
    }

    @objc private func commit() {
        let text = input.stringValue
        input.stringValue = ""
        onSubmit?(text)
    }

    @objc private func hangUpTapped() { onHangUp?() }
    @objc private func stopTapped() { onStop?() }

    public func control(_ control: NSControl, textView: NSTextView,
                        doCommandBy selector: Selector) -> Bool {
        if selector == #selector(NSResponder.insertNewline(_:)) {
            commit()
            return true
        }
        return false
    }
}
