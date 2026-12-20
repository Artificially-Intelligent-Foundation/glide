import Foundation
import GlideCore

public enum JevResponseParser {
    public static func answers(from root: Any) throws -> [String: Any] {
        guard let answers = JSON.value(root, "answers") as? [String: Any] else {
            throw APIError.decode("missing answers")
        }
        return answers
    }

    public static func decision(from root: Any) throws -> JevDecision {
        let answers = try answers(from: root)
        let actionText = JSON.value(answers, "action.choice") as? String ?? "wait"
        let parsed = ToolName.parse(actionText)
        let action = parsed ?? .invalid

        return JevDecision(
            action: action,
            actionConfidence: JSON.value(answers, "action.confidence") as? Double ?? 0,
            doneProbability: JSON.value(answers, "done.noul") as? Double ?? 0,
            blockedProbability: JSON.value(answers, "blocked.noul") as? Double ?? 0,
            effectProbability: JSON.value(answers, "effect.noul") as? Double ?? 0,
            todoDoneProbability: JSON.value(answers, "todo_done.noul") as? Double ?? 0,
            target: box(JSON.value(answers, "target")),
            targetConfidence: (JSON.value(answers, "target.found") as? Double)
                ?? (JSON.value(answers, "target.confidence") as? Double) ?? 0,
            field: box(JSON.value(answers, "field")),
            targetElement: element(JSON.value(answers, "target_element.choice")),
            fieldElement: element(JSON.value(answers, "field_element.choice")),
            gridCell: gridCell(JSON.value(answers, "grid_cell.choice")),
            appName: JSON.value(answers, "app_name.choice") as? String,
            menuPath: JSON.value(answers, "menu_path.choice") as? String,
            mediaCommand: JSON.value(answers, "media_command.choice") as? String,
            dragEnd: box(JSON.value(answers, "drag_to")),
            dragEndElement: element(JSON.value(answers, "drag_end_element.choice")),
            dragDirection: JSON.value(answers, "drag_direction.choice") as? String,
            annotateKind: JSON.value(answers, "annotate_kind.choice") as? String,
            waitMilliseconds: JSON.value(answers, "wait_ms.choice").flatMap { Int(String(describing: $0)) },
            rawAction: parsed == nil ? actionText : nil,
            swipeDirection: JSON.value(answers, "swipe_dir.choice") as? String,
            scrollDirection: JSON.value(answers, "scroll_dir.choice") as? String,
            keyName: JSON.value(answers, "key_name.choice") as? String,
            functionKey: functionKey(JSON.value(answers, "fn_key.choice") as? String),
            inputTokens: JSON.value(root, "usage.input_tokens") as? Int ?? 0
        )
    }

    private static func box(_ any: Any?) -> Box? {
        guard let raw = any as? [String: Any] else { return nil }
        guard let box = raw["box"] as? [String: Any] else { return nil }
        guard let top = box["top"] as? Double, let bottom = box["bottom"] as? Double,
              let left = box["left"] as? Double, let right = box["right"] as? Double
        else { return nil }
        let candidate = Box(top: top, bottom: bottom, left: left, right: right)
        return candidate.isValid ? candidate : nil
    }

    private static func element(_ value: Any?) -> String? {
        guard let text = value as? String, text != "none", !text.isEmpty else { return nil }
        return text
    }

    private static func gridCell(_ value: Any?) -> String? {
        guard let text = value as? String, !text.isEmpty else { return nil }
        return text.uppercased()
    }

    private static func functionKey(_ text: String?) -> Int? {
        guard let text, text.lowercased().hasPrefix("f") else { return nil }
        return Int(text.dropFirst())
    }
}
