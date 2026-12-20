import Foundation
import GlideCore

public enum JevQuestionBuilder {
    public static let maxElementChoices = 40

    public static func questions(capabilities: JevCapabilities = JevCapabilities(),
                                 elements: [ElementInfo] = [],
                                 grid: CoarseGrid? = nil,
                                 apps: [String] = [],
                                 imageReference: String = "the image",
                                 menuItems: [String] = []) -> [String: Any] {
        var questions = baseQuestions()

        // Element ids are exact and free to include, so always offer them and
        // prefer them. The box is a fallback for things the AX tree cannot see.
        if !elements.isEmpty {
            questions["target_element"] = [
                "type": "choice",
                "instructions": "Which listed element to use. Choose `none` only if no listed element fits.",
                "criteria": elementCriteria(elements),
            ]
            let fields = elements.filter { $0.isTextField }
            if !fields.isEmpty {
                questions["field_element"] = [
                    "type": "choice",
                    "instructions": "Which listed element should receive typed text.",
                    "criteria": elementCriteria(fields),
                ]
            }
            questions["drag_end_element"] = [
                "type": "choice",
                "instructions": "Which listed element the drag should end on.",
                "criteria": elementCriteria(elements.filter(\.isEnabled)),
            ]
        }

        if capabilities.supportsBoxes {
            questions["target"] = [
                "type": "box",
                "instructions": "the exact control to click, in \(imageReference)",
            ]
            questions["field"] = [
                "type": "box",
                "instructions": "the text field that should receive input, in \(imageReference)",
            ]
            questions["drag_to"] = [
                "type": "box",
                "instructions": "where the drag should end, in \(imageReference)",
            ]
        }

        if capabilities.usesCoarseGrid, let grid {
            questions["grid_cell"] = [
                "type": "choice",
                "instructions": "Which labelled cell of the coarse grid contains the target. "
                              + "Use this when no listed element fits.",
                "criteria": gridCriteria(grid),
            ]
        }

        // A choice question needs at least two options or the API rejects the
        // whole request (422). With a single candidate the answer is obvious, so
        // the question is omitted and the executor picks the only option.
        if menuItems.count >= 2 {
            var criteria: [String: String] = [:]
            for path in menuItems { criteria[path] = "Press \(path)." }
            questions["menu_path"] = [
                "type": "choice",
                "instructions": "Which menu bar item to press.",
                "criteria": criteria,
            ]
        }

        if apps.count >= 2 {
            var criteria: [String: String] = [:]
            for name in apps { criteria[name] = "Open \(name)." }
            questions["app_name"] = [
                "type": "choice",
                "instructions": "Which application to open.",
                "criteria": criteria,
            ]
        }

        return questions
    }

    // MARK: Base set

    private static func baseQuestions() -> [String: Any] {
        [
            "todo_done": [
                "type": "noul",
                "instructions": "The success condition in `state.todo_active.success` is met on screen.",
                "criteria": [
                    "true": "The active todo item is visibly complete.",
                    "false": "It still needs work.",
                ],
            ],
            "blocked": [
                "type": "noul",
                "instructions": "A modal sheet, alert or system dialog is blocking progress.",
            ],
            "effect": [
                "type": "noul",
                "instructions": "The last action described in `state.last_actions` had its intended effect.",
            ],
            "action": [
                "type": "choice",
                "instructions": "The single best next action to move toward the goal.",
                "criteria": actionCriteria(),
            ],
            "drag_direction": [
                "type": "choice",
                "instructions": "Which way to drag when no end point is known.",
                "criteria": [
                    "left": "Drag left.",
                    "right": "Drag right.",
                    "up": "Drag up.",
                    "down": "Drag down.",
                ],
            ],
            "scroll_dir": [
                "type": "choice",
                "instructions": "Which way the scroll should move the content.",
                "criteria": [
                    "down": "Reveal content further down the page.",
                    "up": "Reveal content further up the page.",
                    "right": "Reveal content to the right.",
                    "left": "Reveal content to the left.",
                ],
            ],
            "key_name": [
                "type": "choice",
                "instructions": "Which key or shortcut to press.",
                "criteria": keyCriteria(),
            ],
            "swipe_dir": [
                "type": "choice",
                "instructions": "Which direction the swipe should travel.",
                "criteria": [
                    "left": "Content moves left, as if flicking toward the previous page.",
                    "right": "Content moves right, as if flicking toward the next page.",
                    "up": "Content moves up.",
                    "down": "Content moves down.",
                ],
            ],
            "fn_key": [
                "type": "choice",
                "instructions": "Which function key to press.",
                "criteria": fnCriteria(),
            ],
            "wait_ms": [
                "type": "choice",
                "instructions": "How long to wait before looking again.",
                "criteria": [
                    "500": "Half a second.",
                    "1000": "One second.",
                    "2000": "Two seconds.",
                    "4000": "Four seconds.",
                ],
            ],
            "annotate_kind": [
                "type": "choice",
                "instructions": "What to draw on the user's screen to point at the target.",
                "criteria": [
                    "label": "A short text label pointing at the target.",
                    "ring": "A ring around the target.",
                ],
            ],
            "media_command": [
                "type": "choice",
                "instructions": "Which media control to press.",
                "criteria": [
                    "playPause": "Play or pause what is playing.",
                    "next": "Skip to the next track.",
                    "previous": "Go back to the previous track.",
                    "mute": "Mute or unmute the output.",
                    "volumeUp": "Turn the volume up.",
                    "volumeDown": "Turn the volume down.",
                ],
            ],
        ]
    }

    private static func actionCriteria() -> [String: String] {
        [
            "click": "Press a button, menu item, checkbox, tab or link.",
            "drag": "Press, move, then release — sliders, selecting text, moving items.",
            "type": "Enter text into a text field.",
            "key": "Press a keyboard shortcut such as return, tab, escape or command-key.",
            "scroll": "Scroll the content of the frontmost window.",
            "swipe": "Perform a two-finger trackpad swipe, for pages, spaces or navigation.",
            "fn": "Press a function key such as brightness, volume or media.",
            "media": "Play, pause, skip, mute or change the volume.",
            "annotate": "Draw a short label or ring on the user's screen to show them something.",
            "open_app": "Launch or switch to an application directly. Fastest way to start an app.",
            "new_window": "Open a new window of the frontmost application.",
            "menu_item": "Press a menu bar item of the frontmost application.",
            "wait": "Nothing should happen yet; the screen is still settling or loading.",
            "ask": "The situation is ambiguous and needs a second opinion.",
        ]
    }

    // MARK: Criteria

    static func elementCriteria(_ elements: [ElementInfo]) -> [String: String] {
        var criteria: [String: String] = ["none": "No listed element is the right target."]
        for element in elements.prefix(maxElementChoices) {
            criteria[element.id] = describe(element)
        }
        return criteria
    }

    static func describe(_ element: ElementInfo) -> String {
        var text = "\(element.id) \(element.role)"
        if !element.label.isEmpty { text += " \"\(element.label)\"" }
        if !element.isEnabled { text += " disabled" }
        return text
    }

    static func gridCriteria(_ grid: CoarseGrid) -> [String: String] {
        var criteria: [String: String] = [:]
        for label in grid.cellLabels { criteria[label] = "Cell \(label)." }
        return criteria
    }

    private static func keyCriteria() -> [String: String] {
        var map: [String: String] = [:]
        for name in ["return", "escape", "tab", "space", "up", "down", "left", "right",
                     "delete", "pageup", "pagedown", "home", "end"] {
            map[name] = "The \(name) key."
        }
        // Spotlight is deliberately absent: launching through cmd+space is slow and
        // brittle compared with the native open_app action.
        for combo in ["cmd+tab", "cmd+w", "cmd+q", "cmd+s", "cmd+c",
                      "cmd+v", "cmd+a", "cmd+z", "cmd+shift+z", "cmd+,"] {
            map[combo] = "The shortcut \(combo)."
        }
        return map
    }

    private static func fnCriteria() -> [String: String] {
        var map: [String: String] = [:]
        for index in 1...12 { map["f\(index)"] = "Function key F\(index)." }
        return map
    }
}
