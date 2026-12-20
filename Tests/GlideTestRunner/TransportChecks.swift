import Foundation
import GlideCore
import GlideTransport

let cannedResponse: [String: Any] = [
    "model": "jev-latest",
    "answers": [
        "done": ["type": "noul", "noul": 0.02],
        "blocked": ["type": "noul", "noul": 0.11],
        "effect": ["type": "noul", "noul": 0.88],
        "action": ["type": "choice", "choice": "click", "confidence": 0.93,
                   "probabilities": ["click": 0.93, "type": 0.05]],
        "target": ["type": "box",
                   "box": ["top": 0.20, "bottom": 0.26, "left": 0.11, "right": 0.19],
                   "confidence": 0.91],
        "field": ["type": "box",
                  "box": ["top": 0.40, "bottom": 0.48, "left": 0.30, "right": 0.60],
                  "confidence": 0.72],
        "swipe_dir": ["type": "choice", "choice": "left"],
        "scroll_dir": ["type": "choice", "choice": "down"],
        "key_name": ["type": "choice", "choice": "cmd+space"],
        "fn_key": ["type": "choice", "choice": "f11"],
    ],
    "usage": ["input_tokens": 1840, "output_tokens": 0],
]

func runTransportChecks() {
    suite("Jev response mapping") {
        guard let decision = try? JevResponseParser.decision(from: cannedResponse) else {
            expect(false, "decision parse failed"); return
        }
        expectEqual(decision.action, .click, "action")
        expectClose(decision.actionConfidence, 0.93, "confidence")
        expectClose(decision.doneProbability, 0.02, "done")
        expectClose(decision.blockedProbability, 0.11, "blocked")
        expectClose(decision.effectProbability, 0.88, "effect")
        expectClose(decision.targetConfidence, 0.91, "target confidence")
        expectEqual(decision.functionKey, 11, "fn key")
        expectEqual(decision.keyName, "cmd+space", "key name")
        expectEqual(decision.swipeDirection, "left", "swipe")
        expectEqual(decision.scrollDirection, "down", "scroll")
        expectEqual(decision.inputTokens, 1840, "tokens")
        expectClose(decision.target?.centerX ?? -1, 0.15, "box centre")

        var unknown = cannedResponse
        var answers = unknown["answers"] as! [String: Any]
        answers["action"] = ["type": "choice", "choice": "teleport"]
        unknown["answers"] = answers
        let unknownDecision = try? JevResponseParser.decision(from: unknown)
        expectEqual(unknownDecision?.action, ToolName.invalid, "unknown action marked invalid")
        expectEqual(unknownDecision?.rawAction, "teleport", "raw action kept for the message")

        var inverted = cannedResponse
        var invertedAnswers = inverted["answers"] as! [String: Any]
        invertedAnswers["target"] = ["type": "box",
                                     "box": ["top": 0.5, "bottom": 0.4, "left": 0.6, "right": 0.3],
                                     "confidence": 0.9]
        inverted["answers"] = invertedAnswers
        let invertedDecision = try? JevResponseParser.decision(from: inverted)
        expect(invertedDecision?.target == nil, "inverted box must be rejected")

        expectThrows("missing answers") {
            _ = try JevResponseParser.decision(from: ["model": "jev"])
        }
    }

    suite("Jev request shape") {
        let observation = Observation(
            request: "turn on do not disturb", goal: "Turn on Do Not Disturb",
            steer: nil, step: 3,
            lastActions: ["Pressed Settings"], screenChanged: true,
            todoActive: TodoItem(id: 0, text: "Open Notifications",
                                 success: "Notifications pane visible", state: .active,
                                 attempts: 1),
            todoNext: "Turn on Do Not Disturb", todoProgress: "1/2",
            focus: "System Settings — Notifications",
            appName: "System Settings", windowTitle: "Notifications",
            backgroundApps: ["Safari", "Finder"], cursor: CGPoint(x: 640, y: 420),
            elements: [ElementInfo(index: 0, role: "Button", label: "Back", value: "",
                                   frame: CGRect(x: 10, y: 10, width: 20, height: 20),
                                   isTextField: false, isEnabled: true)],
            imageJPEG: Data([0x01, 0x02, 0x03]),
            imageSize: CGSize(width: 1280, height: 800),
            screenSize: CGSize(width: 1512, height: 982))

        let body = JevRequestBuilder.body(observation: observation, model: "jev-latest")
        expectEqual(body["model"] as? String, "jev-latest", "model")

        let state = body["state"] as? [String: Any] ?? [:]
        expectEqual(state["goal"] as? String, "Turn on Do Not Disturb", "state.goal")
        expectEqual(state["screen"] as? String, "img", "state.screen placeholder")

        let assets = body["assets"] as? [String: Any] ?? [:]
        let asset = assets["img"] as? [String: Any] ?? [:]
        expectEqual(asset["type"] as? String, "image", "asset type")
        expectEqual(asset["format"] as? String, "jpeg", "asset format")
        expectEqual(asset["data_base64"] as? String,
                    Data([0x01, 0x02, 0x03]).base64EncodedString(), "asset payload")

        let questions = body["questions"] as? [String: Any] ?? [:]
        expectEqual(Set(Array(questions.keys)), [
            "todo_done", "blocked", "effect", "action", "target_element",
            "target", "field", "drag_to", "drag_direction", "drag_end_element",
            "scroll_dir", "key_name", "swipe_dir", "fn_key", "media_command",
            "annotate_kind", "wait_ms",
        ], "question set")
    }

    suite("Jev question primitives") {
        for (name, raw) in JevQuestionBuilder.questions() {
            let question = raw as? [String: Any] ?? [:]
            let type = question["type"] as? String ?? ""
            expect(["noul", "choice", "box"].contains(type), "\(name) has type \(type)")
            if type == "choice" {
                let criteria = question["criteria"] as? [String: String] ?? [:]
                expect(!criteria.isEmpty, "\(name) has no criteria")
            }
        }
        let key = JevQuestionBuilder.questions()["key_name"] as? [String: Any] ?? [:]
        let criteria = key["criteria"] as? [String: String] ?? [:]
        expectEqual(criteria.count, 23, "key criteria count")
        expect(criteria["cmd+space"] == nil, "cmd+space forbidden")
        expect(criteria["cmd+tab"] != nil, "cmd+tab still allowed")
        expect(criteria["return"] != nil, "return present")
    }

    suite("LLM request/response") {
        var off = LLMSettings()
        off.reasoning = "off"
        expect(off.reasoningParameter == nil, "reasoning omitted when off")
        var high = LLMSettings()
        high.reasoning = "high"
        expectEqual(high.reasoningParameter, "high", "reasoning forwarded")

        let settings = LLMSettings(model: "m", maxContextTokens: 8_000, reasoning: "low")
        let body = LLMRequestBuilder.body(
            settings: settings, system: "sys",
            messages: [.user("first"), .assistant("ok"), .user("second")],
            imageJPEG: Data([0x09]))
        let messages = body["messages"] as? [[String: Any]] ?? []
        expectEqual(messages.first?["role"] as? String, "system", "system first")
        expectEqual(messages.last?["role"] as? String, "user", "last is user")
        let content = messages.last?["content"] as? [[String: Any]] ?? []
        expectEqual(content.count, 2, "text + image parts")
        expectEqual(content.last?["type"] as? String, "image_url", "image part")
        expectEqual(body["reasoning_effort"] as? String, "low", "reasoning_effort")

        let stringCase: [String: Any] = ["choices": [["message": ["content": "hello"]]]]
        expectEqual(try? LLMResponseParser.text(from: stringCase), "hello", "string content")
        let partsCase: [String: Any] = ["choices": [["message": [
            "content": [["type": "text", "text": "he"], ["type": "text", "text": "llo"]],
        ]]]]
        expectEqual(try? LLMResponseParser.text(from: partsCase), "hello", "parts content")
        expectThrows("empty choices") {
            _ = try LLMResponseParser.text(from: ["choices": [Any]()])
        }
    }

    suite("Context window") {
        let messages = (0..<50).map {
            LLMMessage.user("message \($0) " + String(repeating: "x", count: 200))
        }
        let trimmed = ContextWindow.trim(messages, system: "sys", maxTokens: 1_000)
        expect(trimmed.count < messages.count, "oldest messages dropped")
        expectEqual(trimmed.last?.text, messages.last?.text, "newest kept")
        expectEqual(ContextWindow.trim([.user("only")], system: "sys", maxTokens: 100).count, 1,
                    "never empties")
    }

    suite("JSON + URLs") {
        expectEqual(URLBuilder.endpoint("https://x.ai/v1/", "/chat/completions").absoluteString,
                    "https://x.ai/v1/chat/completions", "slash join")
        expectEqual(URLBuilder.endpoint("https://x.ai", "v1/systemone").absoluteString,
                    "https://x.ai/v1/systemone", "slash join 2")
        expect(JSON.decodeLoose("{\"a\":1}") != nil, "bare object")
        expect(JSON.decodeLoose("Here:\n```json\n{\"a\":1}\n```\nDone.") != nil, "fenced object")
        expect(JSON.decodeLoose("prefix [1,2,3] suffix") != nil, "array in prose")
        expect(JSON.decodeLoose("no json here") == nil, "rejects prose")
    }

    suite("Jev endpoint resolution") {
        expectEqual(JevEndpoint.url(for: "https://api.typesafe.ai").absoluteString,
                    "https://api.typesafe.ai/v1/systemone", "bare host")
        expectEqual(JevEndpoint.url(for: "https://api.typesafe.ai/").absoluteString,
                    "https://api.typesafe.ai/v1/systemone", "trailing slash")
        expectEqual(JevEndpoint.url(for: "https://api.example.com/v1/decisions").absoluteString,
                    "https://api.example.com/v1/decisions", "full decisions path kept")
        expectEqual(JevEndpoint.url(for: "https://openrouter.ai/api/v1/decisions").absoluteString,
                    "https://openrouter.ai/api/v1/decisions", "openrouter path kept")
        expectEqual(JevEndpoint.url(for: "https://x.ai/v1").absoluteString,
                    "https://x.ai/v1/systemone", "versioned base")
        expectEqual(JevEndpoint.url(for: "https://x.ai/custom/v1/decisions/").absoluteString,
                    "https://x.ai/custom/v1/decisions", "custom path, trailing slash")
        expectEqual(JevEndpoint.url(for: "https://api.example.com/decisions").absoluteString,
                    "https://api.example.com/decisions/v1/systemone", "base path gets the suffix")
        expectEqual(JevEndpoint.url(for: "https://api.example.com/decisions/v1/systemone").absoluteString,
                    "https://api.example.com/decisions/v1/systemone", "full endpoint kept")
    }

    suite("LLM endpoint resolution") {
        expectEqual(LLMEndpoint.url(for: "https://api.openai.com/v1/chat/completions").absoluteString,
                    "https://api.openai.com/v1/chat/completions", "full path kept")
        expectEqual(LLMEndpoint.url(for: "https://api.openai.com/v1").absoluteString,
                    "https://api.openai.com/v1/chat/completions", "versioned base")
        expectEqual(LLMEndpoint.url(for: "https://proxy.example.com/v1").absoluteString,
                    "https://proxy.example.com/v1/chat/completions", "proxy base")
        expectEqual(LLMEndpoint.url(for: "https://proxy.local/v1/chat/completions/").absoluteString,
                    "https://proxy.local/v1/chat/completions", "trailing slash")
        expectEqual(LLMEndpoint.url(for: "https://x.ai").absoluteString,
                    "https://x.ai/v1/chat/completions", "bare host")
    }

    suite("Image dialects") {
        let observation = Observation(
            request: "click reload", goal: "click reload", step: 1,
            lastActions: [], screenChanged: true,
            todoActive: TodoItem(id: 0, text: "click reload", success: "page reloaded"),
            focus: "Safari", appName: "Safari", windowTitle: "Start Page",
            backgroundApps: [], cursor: .zero,
            elements: [], imageJPEG: Data([0x01]),
            imageSize: CGSize(width: 1280, height: 800),
            screenSize: CGSize(width: 1512, height: 982))

        let assets = JevRequestBuilder.body(observation: observation, model: "d1.2",
                                            capabilities: JevCapabilities(), dialect: .assets)
        expect(assets["assets"] != nil, "typeSafe styles images as assets")
        expect(assets["images"] == nil, "no images array in assets dialect")
        let assetsState = assets["state"] as? [String: Any] ?? [:]
        expectEqual(assetsState["screen"] as? String, "img", "placeholder in state")

        let images = JevRequestBuilder.body(observation: observation, model: "d1.2",
                                            capabilities: JevCapabilities(), dialect: .images)
        expect(images["assets"] == nil, "no assets map in images dialect")
        let list = images["images"] as? [String] ?? []
        expectEqual(list.count, 1, "one image entry")
        expect(list.first?.hasPrefix("data:image/jpeg;base64,") == true, "data URL prefix")
        let imagesState = images["state"] as? [String: Any] ?? [:]
        expect(imagesState["screen"] == nil, "no placeholder when using images array")

        let box = (images["questions"] as? [String: Any])?["target"] as? [String: Any] ?? [:]
        expect((box["instructions"] as? String)?.contains("`screen`") == false,
               "box instruction has no placeholder in images dialect")

        expect(JevClient.isShapeRejection(.http(422, "A box question needs exactly one image")),
               "422 mentioning an image is a shape rejection")
        expect(JevClient.isShapeRejection(.http(401, "unauthorized")) == false,
               "auth errors are not retried with another dialect")
    }

    suite("Jev capabilities") {
        let elements = [
            ElementInfo(index: 3, role: "Button", label: "Send", value: "",
                        frame: CGRect(x: 10, y: 10, width: 40, height: 20),
                        isTextField: false, isEnabled: true),
            ElementInfo(index: 7, role: "TextField", label: "Search", value: "",
                        frame: CGRect(x: 10, y: 60, width: 200, height: 24),
                        isTextField: true, isEnabled: true),
        ]
        let observation = Observation(
            request: "email friend@fmhy.bid", goal: "Send it", step: 2,
            lastActions: [], screenChanged: true,
            todoActive: TodoItem(id: 0, text: "Send it", success: "Mail sent"),
            focus: "Mail", appName: "Mail", windowTitle: "New Message",
            backgroundApps: [], cursor: .zero, elements: elements, imageJPEG: Data([0xAA]),
            imageSize: CGSize(width: 1280, height: 800),
            screenSize: CGSize(width: 1512, height: 982),
            grid: .standard)

        func questions(_ body: [String: Any]) -> [String: Any] {
            body["questions"] as? [String: Any] ?? [:]
        }

        let full = JevRequestBuilder.body(observation: observation, model: "m",
                                          capabilities: JevCapabilities())
        expect(full["assets"] != nil, "boxes mode sends the screenshot")
        expect(questions(full)["target"] != nil, "boxes mode asks for a box")
        expect(questions(full)["target_element"] != nil, "element choice always offered")
        expect(questions(full)["todo_done"] != nil, "todo_done asked every step")

        let noBox = JevCapabilities(sendsImages: true, supportsBoxes: false)
        let noBoxBody = JevRequestBuilder.body(observation: observation, model: "m",
                                               capabilities: noBox)
        expect(noBoxBody["assets"] != nil, "images without boxes still sends the screenshot")
        expect(questions(noBoxBody)["target"] == nil, "no box question when unsupported")
        expect(questions(noBoxBody)["target_element"] != nil, "falls back to element choice")
        expect(questions(noBoxBody)["field_element"] != nil, "falls back to field choice")
        expect(questions(noBoxBody)["grid_cell"] != nil, "offers the coarse grid")
        let gridCriteria = (questions(noBoxBody)["grid_cell"] as? [String: Any])?["criteria"] as? [String: String] ?? [:]
        expectEqual(gridCriteria.count, 48, "8x6 grid cells")

        let textOnly = JevCapabilities(sendsImages: false)
        let textBody = JevRequestBuilder.body(observation: observation, model: "m",
                                              capabilities: textOnly)
        expect(textBody["assets"] == nil, "text-only sends no asset")
        let textState = textBody["state"] as? [String: Any] ?? [:]
        expect(textState["screen"] == nil, "text-only has no screen placeholder")
        expect(questions(textBody)["grid_cell"] == nil, "no grid without images")
        expect(questions(textBody)["target_element"] != nil, "still offers elements")

        expect(JevCapabilities(sendsImages: false, supportsBoxes: true).supportsBoxes == false,
               "boxes require images")
        expect(JevCapabilities(sendsImages: true, supportsBoxes: false).usesCoarseGrid,
               "coarse grid only when images can be seen")

        let elementCriteria = (questions(noBoxBody)["target_element"] as? [String: Any])?["criteria"] as? [String: String] ?? [:]
        expect(elementCriteria[elements[0].id] != nil, "element offered under its stable id")
        expect(elementCriteria["none"] != nil, "none offered")
    }

    suite("Coarse grid mapping") {
        let grid = CoarseGrid(columns: 8, rows: 6)
        expectEqual(grid.cellLabels.count, 48, "48 cells")
        expectEqual(grid.cellLabels.first, "A1", "first cell")
        expectEqual(grid.cellLabels.last, "H6", "last cell")

        if let topLeft = grid.rect(for: "A1") {
            expectClose(topLeft.left, 0, "A1 left")
            expectClose(topLeft.top, 0, "A1 top")
            expectClose(topLeft.right, 0.125, "A1 right")
            expectClose(topLeft.bottom, 1.0 / 6.0, "A1 bottom")
        } else {
            expect(false, "A1 missing")
        }
        if let bottomRight = grid.rect(for: "h6") {
            expectClose(bottomRight.right, 1.0, "H6 right")
            expectClose(bottomRight.bottom, 1.0, "H6 bottom")
        } else {
            expect(false, "h6 (lowercase) missing")
        }
        expect(grid.rect(for: "Z9") == nil, "out of range rejected")
        expect(grid.rect(for: "A0") == nil, "row 0 rejected")
    }

    suite("Fallback answer parsing") {
        var response = cannedResponse
        var answers = response["answers"] as! [String: Any]
        answers["target_element"] = ["type": "choice", "choice": "a1b2c3"]
        answers["field_element"] = ["type": "choice", "choice": "d4e5f6"]
        answers["grid_cell"] = ["type": "choice", "choice": "b3"]
        answers["app_name"] = ["type": "choice", "choice": "Finder"]
        response["answers"] = answers

        let decision = try? JevResponseParser.decision(from: response)
        expectEqual(decision?.targetElement, "a1b2c3", "element id parsed")
        expectEqual(decision?.fieldElement, "d4e5f6", "field element parsed")
        expectEqual(decision?.gridCell, "B3", "grid cell normalised to upper case")
        expectEqual(decision?.appName, "Finder", "app name parsed")

        var none = response
        var noneAnswers = none["answers"] as! [String: Any]
        noneAnswers["target_element"] = ["type": "choice", "choice": "none"]
        none["answers"] = noneAnswers
        expect((try? JevResponseParser.decision(from: none))?.targetElement == nil,
               "none means no element")
    }

    suite("Choice questions need two options") {
        func choiceCount(_ q: [String: Any]) -> Int {
            (q["criteria"] as? [String: Any])?.count ?? 0
        }
        let one = JevQuestionBuilder.questions(apps: ["Finder"], menuItems: ["File > New"])
        expect(one["app_name"] == nil, "single app: question omitted")
        expect(one["menu_path"] == nil, "single menu item: question omitted")

        let two = JevQuestionBuilder.questions(apps: ["Finder", "Safari"],
                                               menuItems: ["File > New", "File > Open"])
        expect(two["app_name"] != nil, "two apps: question present")
        expect(two["menu_path"] != nil, "two menu items: question present")

        for (name, raw) in JevQuestionBuilder.questions() {
            guard let question = raw as? [String: Any],
                  question["type"] as? String == "choice" else { continue }
            expect(choiceCount(question) >= 2, "\(name) has at least two options")
        }
    }

    suite("Menu bar + new tools") {
        let observation = Observation(
            request: "new window in finder", goal: "open a new window",
            step: 1, lastActions: [], screenChanged: true,
            todoActive: TodoItem(id: 0, text: "new window", success: "a window is open"),
            focus: "Finder", appName: "Finder",
            windowTitle: "Downloads", backgroundApps: [], cursor: .zero,
            elements: [], imageJPEG: Data([0x01]),
            imageSize: CGSize(width: 1280, height: 800),
            screenSize: CGSize(width: 1512, height: 982),
            menuItems: ["File > New Finder Window", "File > Close Window"])

        let body = JevRequestBuilder.body(observation: observation, model: "d1.2",
                                          capabilities: JevCapabilities())
        let state = body["state"] as? [String: Any] ?? [:]
        expect((state["menu_bar"] as? [String])?.count == 2, "menu bar in state")

        let questions = body["questions"] as? [String: Any] ?? [:]
        let menu = questions["menu_path"] as? [String: Any] ?? [:]
        let criteria = menu["criteria"] as? [String: String] ?? [:]
        expectEqual(criteria["File > New Finder Window"], "Press File > New Finder Window.",
                    "menu criteria keyed by path")

        let actions = (questions["action"] as? [String: Any])?["criteria"] as? [String: String] ?? [:]
        expect(actions["new_window"] != nil, "new_window offered")
        expect(actions["menu_item"] != nil, "menu_item offered")

        var response = cannedResponse
        var answers = response["answers"] as! [String: Any]
        answers["action"] = ["type": "choice", "choice": "menu_item"]
        answers["menu_path"] = ["type": "choice", "choice": "File > New Finder Window"]
        response["answers"] = answers
        let decision = try? JevResponseParser.decision(from: response)
        expectEqual(decision?.action, .menuItem, "menu_item parses")
        expectEqual(decision?.menuPath, "File > New Finder Window", "menu path parsed")
    }

    suite("Element digest") {
        let element = ElementInfo(index: 7, role: "Switch", label: "Do Not Disturb", value: "off",
                                  frame: CGRect(x: 410, y: 220, width: 38, height: 22),
                                  isTextField: false, isEnabled: true)
        let line = ElementDigest.line(element)
        expect(line.hasPrefix("\(element.id) Switch \"Do Not Disturb\""), "digest prefix — got \(line)")
        expect(line.contains("(410,220,38,22)"), "digest rect")
    }
}
