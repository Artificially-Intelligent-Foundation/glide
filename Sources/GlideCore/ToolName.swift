public enum ToolName: String, CaseIterable, Sendable {
    case click, drag, type, key, scroll, swipe, fn
    case openApp = "open_app"
    case newWindow = "new_window"
    case media = "media"
    case annotate = "annotate"
    case menuItem = "menu_item"
    case wait, ask, done
    /// Not offered to the model. Produced only when the model names an action
    /// Glide does not implement, so the failure can name it.
    case invalid = "__invalid__"

    /// Tolerant parsing: models and proxies disagree about `open_app` vs `openApp`
    /// vs `Open App`.
    public static func parse(_ raw: String) -> ToolName? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let direct = ToolName(rawValue: trimmed) { return direct }
        let normalised = normalise(trimmed)
        return allCases.first { normalise($0.rawValue) == normalised && $0 != .invalid }
    }

    private static func normalise(_ text: String) -> String {
        text.lowercased()
            .replacingOccurrences(of: "_", with: "")
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: " ", with: "")
    }
}
