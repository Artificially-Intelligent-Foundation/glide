import CoreGraphics
import Foundation
import GlideAction
import GlideCore
import GlidePerception
import GlideTransport

@MainActor
public final class ActionExecutor {
    public static let maxWaitMilliseconds = 4000

    private let input: InputController
    private let accessibility: AccessibilityService
    private let menuBar = MenuBarReader()

    public init(input: InputController, accessibility: AccessibilityService) {
        self.input = input
        self.accessibility = accessibility
    }

    private enum Target {
        case element(Int)
        case point(CGPoint)
    }

    /// - Parameters:
    ///   - escalateScroll: the previous scroll had no visible effect, so use keys.
    ///   - wheelAllowed: false when the deployment/config wants keyboard scrolling.
    public func execute(_ decision: JevDecision,
                        bundle: ObservationBundle,
                        goal: String,
                        request: String,
                        recentSteps: [String],
                        llm: OpenAICompatibleClient,
                        escalateScroll: Bool = false,
                        wheelAllowed: Bool = true) async -> ActionResult {
        let snapshot = bundle.snapshot
        let screen = bundle.observation.screenSize

        switch decision.action {
        case .click:
            guard let target = resolveTarget(decision, bundle: bundle) else {
                return .failed("No target.")
            }
            return click(target, snapshot: snapshot, screen: screen, bundle: bundle)

        case .drag:
            return drag(decision, bundle: bundle)

        case .annotate:
            return await annotate(decision, bundle: bundle, request: request, llm: llm)

        case .type:
            guard let target = resolveTarget(decision, bundle: bundle, preferField: true) else {
                return .failed("No field.")
            }
            return await type(target, snapshot: snapshot, screen: screen, goal: goal,
                              request: request, recentSteps: recentSteps, llm: llm)

        case .key:
            guard let name = decision.keyName else { return .failed("No key.") }
            let folded = name.lowercased().replacingOccurrences(of: " ", with: "")
            if folded == "cmd+space" || folded == "command+space" || folded == "spotlight" {
                return .failed("Spotlight is off. Use open_app.")
            }
            let parts = name.split(separator: "+").map(String.init)
            let modifiers = Array(parts.dropLast())
            let key = parts.last ?? name
            let ok = input.key(key, modifiers: modifiers)
            return ok ? ActionResult(text: "Pressed \(name).") : .failed("Unknown key \(name).")

        case .scroll:
            return scroll(decision, bundle: bundle, escalate: escalateScroll, wheelAllowed: wheelAllowed)

        case .swipe:
            let direction = SwipeDirection(rawValue: decision.swipeDirection ?? "left") ?? .left
            input.swipe(direction)
            return ActionResult(text: "Swiped \(direction.rawValue).")

        case .openApp:
            let onlySuggestion = bundle.observation.apps.count == 1
                ? bundle.observation.apps.first : nil
            guard let name = decision.appName ?? onlySuggestion else {
                return .failed("No application named.")
            }
            let outcome = AppCatalog.open(named: name)
            return ActionResult(text: outcome.message)

        case .newWindow:
            // Prefer the app's own menu item, so it works in apps where ⌘N is not "new window".
            if menuBar.press(path: "New Window") || menuBar.press(path: "New Finder Window") {
                return ActionResult(text: "Opened a new window.")
            }
            guard input.key("n", modifiers: ["cmd"]) else {
                return .failed("No way to open a new window here.")
            }
            return ActionResult(text: "Opened a new window.")

        case .media:
            guard let name = decision.mediaCommand,
                  let command = MediaKeys.Command(rawValue: name) else {
                return .failed("Unknown media command.")
            }
            MediaKeys.press(command)
            return ActionResult(text: "Pressed \(name).")

        case .menuItem:
            guard let path = decision.menuPath else { return .failed("No menu item.") }
            guard menuBar.press(path: path) else {
                return .failed("Couldn’t press “\(path)”.")
            }
            return ActionResult(text: "Pressed “\(path)”.")

        case .fn:
            let index = decision.functionKey ?? 1
            input.functionKey(index)
            return ActionResult(text: "Pressed F\(index).")

        case .wait:
            // Capped at 4 seconds: waiting is for letting something settle, not a stall.
            let requested = decision.waitMilliseconds ?? 700
            let milliseconds = min(max(requested, 0), ActionExecutor.maxWaitMilliseconds)
            try? await Task.sleep(nanoseconds: UInt64(milliseconds) * 1_000_000)
            return ActionResult(text: "Waited \(milliseconds) ms.")

        case .ask, .done, .invalid:
            return ActionResult(text: "No action.")
        }
    }

    // MARK: Resolution (box → element → grid cell)

    private func resolveTarget(_ decision: JevDecision,
                               bundle: ObservationBundle,
                               preferField: Bool = false) -> Target? {
        let element = preferField ? (decision.fieldElement ?? decision.targetElement)
                                  : decision.targetElement
        if let id = element, let match = bundle.snapshot.elements.first(where: { $0.id == id }) {
            if bundle.snapshot.refs.indices.contains(match.index) { return .element(match.index) }
            return .point(CGPoint(x: match.frame.midX, y: match.frame.midY))
        }

        let box = preferField ? (decision.field ?? decision.target) : decision.target
        if let box {
            let transform = PictureTransform(imageSize: bundle.observation.imageSize,
                                             screenSize: bundle.observation.screenSize)
            return .point(transform.point(for: box))
        }

        if let cell = decision.gridCell,
           let grid = bundle.observation.grid,
           let rect = grid.rect(for: cell) {
            let transform = PictureTransform(imageSize: bundle.observation.imageSize,
                                             screenSize: bundle.observation.screenSize)
            return .point(transform.point(for: rect))
        }
        return nil
    }

    private func point(for target: Target, snapshot: AccessibilitySnapshot,
                       screen: CGSize) -> CGPoint? {
        switch target {
        case .element(let index):
            return snapshot.elements.first { $0.index == index }.map {
                CGPoint(x: $0.frame.midX, y: $0.frame.midY)
            }
        case .point(let point):
            return point
        }
    }

    // MARK: Click

    private func click(_ target: Target, snapshot: AccessibilitySnapshot,
                       screen: CGSize,
                       bundle: ObservationBundle) -> ActionResult {
        switch target {
        case .element(let index):
            guard let element = snapshot.elements.first(where: { $0.index == index }) else {
                return .failed("The element is gone.")
            }
            let centre = CGPoint(x: element.frame.midX, y: element.frame.midY)
            if accessibility.press(index: index, in: snapshot) {
                Log.event("click", "ax-press #\(index) “\(element.spokenName)”")
                return ActionResult(text: "Pressed “\(element.spokenName)”.", point: centre,
                                    didClick: true)
            }
            input.click(at: centre)
            return ActionResult(text: "Clicked.", point: centre, didClick: true)

        case .point(let anchor):
            // Only press a real leaf control; a container's AXPress does nothing
            // useful and silently eats the click. Snap to its *centre*, and only
            // when the point is really inside it.
            if let leaf = accessibility.pressTarget(at: anchor, in: snapshot) {
                let centre = CGPoint(x: leaf.frame.midX, y: leaf.frame.midY)
                if accessibility.press(index: leaf.index, in: snapshot) {
                    Log.event("click", String(format: "ax-press #%d “%@” at %.0f,%.0f",
                                              leaf.index, leaf.spokenName, centre.x, centre.y))
                    return ActionResult(text: "Pressed “\(leaf.spokenName)”.", point: centre,
                                        didClick: true)
                }
                input.click(at: centre)
                return ActionResult(text: "Clicked “\(leaf.spokenName)”.", point: centre,
                                    didClick: true)
            }

            Log.event("click", String(format: "raw-click %.0f,%.0f", anchor.x, anchor.y))
            input.click(at: anchor)

            // Confirm the click landed somewhere that matters.
            usleep(60_000)
            let after = accessibility.snapshot(limit: 120, screenSize: screen)
            if let tube = accessibility.elementIndex(at: anchor, in: after),
               let element = after.elements.first(where: { $0.index == tube }) {
                Log.event("click", "raw-click landed on “\(element.spokenName)”")
                return ActionResult(text: "Clicked “\(element.spokenName)”.",
                                    point: anchor, didClick: true)
            }
            return ActionResult(text: "Clicked, but nothing is under that point.",
                                point: anchor, didClick: true)
        }
    }

    // MARK: Annotate

    private func annotate(_ decision: JevDecision, bundle: ObservationBundle,
                          request: String, llm: OpenAICompatibleClient) async -> ActionResult {
        let box: Box
        if let target = decision.target {
            box = target
        } else if let id = decision.targetElement,
                  let element = bundle.observation.elements.first(where: { $0.id == id }) {
            box = Box.box(for: element, in: bundle.observation.screenSize)
        } else {
            return .failed("Nothing to point at.")
        }

        let kind: Annotation.Kind = decision.annotateKind == "ring" ? .ring : .label
        var text = ""
        if kind == .label {
            let prompt = """
            Request: \(request)
            Target: \(decision.targetElement.flatMap { id in bundle.observation.elements.first { $0.id == id }?.spokenName } ?? "the selected control")
            """
            text = (try? await llm.complete(system: Prompts.annotator, messages: [.user(prompt)]))?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if text.count > 40 { text = String(text.prefix(40)) }
        }

        let annotation = Annotation(kind: kind, rect: box, text: text)
        AnnotationStore.shared.add(annotation)
        let centre = PictureTransform(imageSize: bundle.observation.imageSize,
                                      screenSize: bundle.observation.screenSize).point(for: box)
        return ActionResult(text: kind == .ring ? "Drew a ring." : "Drew “\(text)”.",
                            point: centre)
    }

    // MARK: Drag

    private func drag(_ decision: JevDecision, bundle: ObservationBundle) -> ActionResult {
        guard let start = resolveTarget(decision, bundle: bundle) else {
            return .failed("No drag start.")
        }
        let screen = bundle.observation.screenSize
        guard let startPoint = point(for: start, snapshot: bundle.snapshot, screen: screen) else {
            return .failed("The drag start is gone.")
        }

        let endPoint: CGPoint
        if let endBox = decision.dragEnd {
            let transform = PictureTransform(imageSize: bundle.observation.imageSize,
                                             screenSize: screen)
            endPoint = transform.point(for: endBox)
        } else if let endID = decision.dragEndElement,
                  let element = bundle.snapshot.elements.first(where: { $0.id == endID }) {
            endPoint = CGPoint(x: element.frame.midX, y: element.frame.midY)
        } else if let direction = decision.dragDirection {
            let distance: CGFloat = min(screen.width, screen.height) * 0.25
            switch direction {
            case "left":  endPoint = CGPoint(x: startPoint.x - distance, y: startPoint.y)
            case "right": endPoint = CGPoint(x: startPoint.x + distance, y: startPoint.y)
            case "up":    endPoint = CGPoint(x: startPoint.x, y: startPoint.y - distance)
            default:      endPoint = CGPoint(x: startPoint.x, y: startPoint.y + distance)
            }
        } else {
            return .failed("No drag end.")
        }

        input.drag(from: startPoint, to: endPoint)
        return ActionResult(text: "Dragged.", point: endPoint, didClick: true)
    }

    // MARK: Type

    private func type(_ target: Target,
                      snapshot: AccessibilitySnapshot,
                      screen: CGSize,
                      goal: String,
                      request: String,
                      recentSteps: [String],
                      llm: OpenAICompatibleClient) async -> ActionResult {
        // `IsSecureEventInputEnabled` is global and often stuck on after a password
        // prompt, so it must not veto the accessibility rungs — only the keyboard ones.
        let keyboardBlocked = input.isSecureInputEnabled

        let anchor = point(for: target, snapshot: snapshot, screen: screen)
        var index: Int?
        if case .element(let direct) = target {
            index = direct
        } else if let anchor {
            index = accessibility.elementIndex(at: anchor, in: snapshot)
        }
        let label = index.flatMap { idx in
            snapshot.elements.first { $0.index == idx }?.spokenName
        } ?? ""

        if let index, accessibility.isSecureField(index: index, in: snapshot) {
            return .failed("That’s a password field.")
        }
        if keyboardBlocked {
            Log.event("type", "secure keyboard entry is on system-wide; keyboard rungs disabled")
        }

        let text: String
        do {
            text = try await TextBridge.text(request: request, goal: goal,
                                             recentSteps: recentSteps,
                                             fieldLabel: label,
                                             app: snapshot.focus, llm: llm)
        } catch {
            return .failed("No text available.")
        }
        guard !text.isEmpty else { return .failed("Empty text.") }

        Log.event("type", "target=\(target) label=\(label) text=\(text.count) chars")

        // 1. Take focus and confirm it.
        if let index {
            accessibility.focus(index: index, in: snapshot)
            if !accessibility.isFocused(index: index, in: snapshot), let anchor {
                input.click(at: anchor)
                usleep(120_000)
                accessibility.focus(index: index, in: snapshot)
            }
        }

        // 2. Replace the value outright. Native fields honour this.
        func shown(_ index: Int) -> String {
            let value = accessibility.value(index: index, in: snapshot) ?? ""
            return value.count > 48 ? String(value.prefix(48)) + "…" : value
        }

        if let index, accessibility.replaceText(text, index: index, in: snapshot),
           accessibility.value(index: index, in: snapshot)?.contains(text) == true {
            Log.event("type", "rung=ax-value ok")
            return ActionResult(text: "Filled “\(label)” with “\(shown(index))”.",
                                point: anchor)
        }

        // 3. Select-all then insert at the caret. WebKit / Electron honour this.
        if let index, accessibility.insertText(text, index: index, in: snapshot),
           accessibility.value(index: index, in: snapshot)?.contains(text) == true {
            Log.event("type", "rung=ax-insert ok")
            return ActionResult(text: "Filled “\(label)” with “\(shown(index))”.",
                                point: anchor)
        }

        // 4. Click and send real key events — impossible while secure input is on.
        guard !keyboardBlocked else {
            return .failed("Secure keyboard entry is on system-wide. "
                         + "macOS often leaves it on after a password prompt; "
                         + "quit that app and try again.")
        }
        if let anchor {
            input.click(at: anchor)
            usleep(140_000)
        }
        // Replace whatever is there: without this the caret lands mid-text and the
        // new string is spliced into the old one.
        input.key("a", modifiers: ["cmd"])
        usleep(60_000)
        input.type(text)
        usleep(120_000)

        if let index, accessibility.value(index: index, in: snapshot)?.contains(text) == true {
            Log.event("type", "rung=key-events ok")
            return ActionResult(text: "Typed into “\(label)” — “\(shown(index))”.",
                                point: anchor)
        }
        Log.event("type", "all rungs failed — field unchanged")

        // Report the real outcome; an unverified success would keep the loop going.
        return ActionResult(
            text: "Typed “\(text.prefix(24))” into “\(label)”, but the field still looks unchanged.",
            point: anchor,
            didClick: anchor != nil)
    }

    // MARK: Scroll (wheel → keyboard)

    private func scroll(_ decision: JevDecision,
                        bundle: ObservationBundle,
                        escalate: Bool,
                        wheelAllowed: Bool) -> ActionResult {
        let direction = decision.scrollDirection ?? "down"
        let sign: Int32 = (direction == "down" || direction == "right") ? -1 : 1
        let horizontal = (direction == "left" || direction == "right")

        if wheelAllowed && !escalate {
            // The wheel lands wherever the pointer is, so aim it first.
            if let target = resolveTarget(decision, bundle: bundle),
               let anchor = point(for: target, snapshot: bundle.snapshot,
                                  screen: bundle.observation.screenSize) {
                input.move(to: anchor)
                usleep(30_000)
            }
            input.scroll(vertical: horizontal ? 0 : sign * 620,
                         horizontal: horizontal ? sign * 620 : 0)
            return ActionResult(text: "Scrolled \(direction).")
        }

        let key: String
        switch direction {
        case "up": key = "pageup"
        case "left": key = "left"
        case "right": key = "right"
        default: key = "pagedown"
        }
        guard input.key(key) else { return .failed("No scroll fallback available.") }
        return ActionResult(text: "Scrolled \(direction) with \(key).")
    }
}
