import GlideCore

/// The one line the user sees before anything happens.
public enum IntentDescription {
    public static func text(for decision: JevDecision, elements: [ElementInfo]) -> String {
        switch decision.action {
        case .click:
            if let name = targetName(elements) { return "Click “\(name)”" }
            return "Click"
        case .drag:
            return "Drag \(decision.dragDirection ?? "across")"
        case .annotate:
            return decision.annotateKind == "ring" ? "Draw a ring" : "Draw a label"
        case .type:
            if let name = targetName(elements, box: decision.field ?? decision.target) {
                return "Type into “\(name)”"
            }
            return "Type"
        case .key:
            return "Press \(decision.keyName ?? "a key")"
        case .scroll:
            return "Scroll \(decision.scrollDirection ?? "down")"
        case .swipe:
            return "Swipe \(decision.swipeDirection ?? "left")"
        case .openApp:
            return "Open \(decision.appName ?? "an app")"
        case .newWindow:
            return "New window"
        case .menuItem:
            return "Press \(decision.menuPath ?? "a menu item")"
        case .media:
            return "Press \(decision.mediaCommand ?? "play/pause")"
        case .fn:
            return "Press F\(decision.functionKey ?? 1)"
        case .wait:
            return "Wait"
        case .ask:
            return "Check with the model"
        case .done:
            return "Finish"
        case .invalid:
            return "Unknown action"
        }
    }

    /// Gerund form, for the pill's live status line.
    public static func friendly(for decision: JevDecision, elements: [ElementInfo]) -> String {
        switch decision.action {
        case .click:  return resolveName(decision, elements).map { "Clicking “\($0)”" } ?? "Clicking"
        case .drag:   return "Dragging \(decision.dragDirection ?? "")".trimmingCharacters(in: .whitespaces)
        case .annotate: return decision.annotateKind == "ring" ? "Drawing a ring" : "Drawing a label"
        case .type:   return resolveName(decision, elements).map { "Typing into “\($0)”" } ?? "Typing"
        case .key:    return "Pressing \(decision.keyName ?? "a key")"
        case .scroll: return "Scrolling \(decision.scrollDirection ?? "down")"
        case .swipe:  return "Swiping \(decision.swipeDirection ?? "left")"
        case .openApp: return "Opening \(decision.appName ?? "an app")"
        case .newWindow: return "Opening a new window"
        case .menuItem: return "Pressing \(decision.menuPath ?? "a menu item")"
        case .media: return "Pressing \(decision.mediaCommand ?? "play/pause")"
        case .fn:     return "Pressing F\(decision.functionKey ?? 1)"
        case .wait:   return "Waiting"
        case .ask:    return "Checking"
        case .done:   return "Finishing"
        case .invalid: return "Unknown action"
        }
    }

    static func resolveName(_ decision: JevDecision, _ elements: [ElementInfo]) -> String? {
        if let index = decision.targetElement ?? decision.fieldElement,
           let element = elements.first(where: { $0.id == index }),
           !element.spokenName.isEmpty {
            return element.spokenName
        }
        return elements.first { !$0.label.isEmpty }?.label
    }

    private static func targetName(_ elements: [ElementInfo], box: Box? = nil) -> String? {
        guard let box else { return elements.first?.label.isEmpty == false ? elements.first?.label : nil }
        _ = box
        return elements.first?.label.isEmpty == false ? elements.first?.label : nil
    }
}
