import Foundation
import GlideAction
import GlideBrain
import GlideCore

func runCoreChecks() {
    suite("Box geometry") {
        let box = Box(top: 0.2, bottom: 0.4, left: 0.1, right: 0.3)
        expect(box.isValid, "valid box")
        expectClose(box.centerX, 0.2, "centre x")
        expectClose(box.centerY, 0.3, "centre y")
        let point = box.point(in: CGSize(width: 1000, height: 500))
        expectClose(point.x, 200, "point x")
        expectClose(point.y, 150, "point y")
        expect(!Box(top: 0.5, bottom: 0.4, left: 0.1, right: 0.3).isValid, "inverted vertically")
        expect(!Box(top: 0.2, bottom: 0.4, left: 0.3, right: 0.1).isValid, "inverted horizontally")
    }

    suite("Element naming") {
        func element(_ label: String, _ value: String) -> ElementInfo {
            ElementInfo(index: 0, role: "AXButton", label: label, value: value,
                        frame: .zero, isTextField: false, isEnabled: true)
        }
        expectEqual(element("Send", "x").spokenName, "Send", "label wins")
        expectEqual(element("", "typed").spokenName, "typed", "value fallback")
        expectEqual(element("", "").spokenName, "Button", "role fallback")
    }

    suite("Intent copy") {
        let elements = [ElementInfo(index: 0, role: "Button", label: "Do Not Disturb", value: "",
                                    frame: .zero, isTextField: false, isEnabled: true)]
        let click = JevDecision(action: .click, target: Box(top: 0, bottom: 1, left: 0, right: 1))
        expectEqual(IntentDescription.text(for: click, elements: elements),
                    "Click “Do Not Disturb”", "click copy")
        expectEqual(IntentDescription.text(for: JevDecision(action: .key, keyName: "escape"),
                                           elements: []), "Press escape", "key copy")
        expectEqual(IntentDescription.text(for: JevDecision(action: .fn, functionKey: 11),
                                           elements: []), "Press F11", "fn copy")
        expectEqual(IntentDescription.text(for: JevDecision(action: .swipe, swipeDirection: "left"),
                                           elements: []), "Swipe left", "swipe copy")
        expectEqual(IntentDescription.text(for: JevDecision(action: .scroll, scrollDirection: "up"),
                                           elements: []), "Scroll up", "scroll copy")
        expectEqual(IntentDescription.text(for: JevDecision(action: .wait), elements: []),
                    "Wait", "wait copy")
    }

    suite("Friendly status copy") {
        let elements = [ElementInfo(index: 0, role: "Button", label: "Do Not Disturb", value: "",
                                    frame: .zero, isTextField: false, isEnabled: true)]
        expectEqual(IntentDescription.friendly(
            for: JevDecision(action: .click, target: Box(top: 0, bottom: 1, left: 0, right: 1)),
            elements: elements), "Clicking “Do Not Disturb”", "click gerund")

        expectEqual(IntentDescription.friendly(
            for: JevDecision(action: .click, target: Box(top: 0, bottom: 1, left: 0, right: 1),
                             targetElement: elements[0].id),
            elements: elements), "Clicking “Do Not Disturb”", "element id wins")

        expectEqual(IntentDescription.friendly(for: JevDecision(action: .swipe, swipeDirection: "left"),
                                               elements: []), "Swiping left", "swipe gerund")
        expectEqual(IntentDescription.friendly(for: JevDecision(action: .key, keyName: "escape"),
                                               elements: []), "Pressing escape", "key gerund")
        expectEqual(IntentDescription.friendly(for: JevDecision(action: .scroll, scrollDirection: "up"),
                                               elements: []), "Scrolling up", "scroll gerund")
        expectEqual(IntentDescription.friendly(for: JevDecision(action: .wait), elements: []),
                    "Waiting", "wait gerund")
    }

    suite("App catalogue") {
        let apps = AppCatalog.installed()
        expect(apps.count > 5, "found installed apps (\(apps.count))")
        expect(apps.contains { $0.name == "Finder" } || apps.contains { $0.name == "Safari" },
               "system apps present")

        let suggestions = AppCatalog.suggestions(for: "open finder", limit: 12)
        expect(!suggestions.isEmpty, "suggestions non-empty")
        expectEqual(suggestions.first?.name, "Finder", "goal match ranks first")
        expect(suggestions.count <= 12, "shortlist bounded")

        expect(AppCatalog.find("Finder") != nil, "find by exact name")
        expect(AppCatalog.find("finder") != nil, "find is case insensitive")
        expect(AppCatalog.find("definitely-not-an-app") == nil, "unknown app rejected")
    }

    suite("Picture transform") {
        let transform = PictureTransform(imageSize: CGSize(width: 1280, height: 800),
                                         screenSize: CGSize(width: 1512, height: 982))
        expectClose(Double(transform.scaleX), 1512.0 / 1280.0, "scale x")
        expectClose(Double(transform.scaleY), 982.0 / 800.0, "scale y")

        let box = Box(top: 0.2, bottom: 0.4, left: 0.1, right: 0.3)
        let point = transform.point(for: box)
        expectClose(Double(point.x), 0.2 * 1512, "point x")
        expectClose(Double(point.y), 0.3 * 982, "point y")

        // round-trip: screen → image → screen must be identity
        let imagePoint = transform.imagePoint(for: point)
        let back = transform.screenPoint(forImagePoint: imagePoint)
        expectClose(Double(back.x), Double(point.x), "round-trip x")
        expectClose(Double(back.y), Double(point.y), "round-trip y")
    }

    suite("Broad subtasks") {
        var plan = TaskPlan(items: [
            TodoItem(id: 0, text: "Open Gmail", success: "Gmail is on screen"),
            TodoItem(id: 1, text: "Compose the message", success: "Draft is ready", isBroad: true),
            TodoItem(id: 2, text: "Send", success: "Sent"),
        ])
        plan.start()
        expectEqual(plan.active?.text, "Open Gmail", "first item active")
        plan.completeActive()
        expectEqual(plan.active?.text, "Compose the message", "broad item active")
        expect(plan.active?.isBroad == true, "marked broad")

        plan.expandActive(with: [("Click Compose", "Compose window open"),
                                 ("Fill To", "To has the address"),
                                 ("Fill subject", "Subject set")])
        expectEqual(plan.items.count, 5, "one broad item replaced by three steps: 3 - 1 + 3")
        expectEqual(plan.active?.text, "Click Compose", "first concrete step active")
        expectEqual(plan.items.last?.text, "Send", "trailing item preserved")
        expectEqual(plan.progress, "2/5", "progress reflects expansion")
        expect(plan.items.allSatisfy { $0.isBroad == false }, "expanded steps are not broad")
    }

    suite("Voice steering") {
        expectEqual(VoiceSteering.classify("open the settings app", agentBusy: false),
                    .request("open the settings app"), "idle speech is a request")
        expectEqual(VoiceSteering.classify("open the settings app", agentBusy: true),
                    .steer("open the settings app"), "busy speech is a steer")

        expectEqual(VoiceSteering.classify("stop", agentBusy: true), .stop, "stop")
        expectEqual(VoiceSteering.classify("Stop!", agentBusy: true), .stop, "stop with punctuation")
        expectEqual(VoiceSteering.classify("  never mind ", agentBusy: true), .stop, "never mind")
        expectEqual(VoiceSteering.classify("cancel", agentBusy: false), .stop, "cancel while idle")

        expectEqual(VoiceSteering.classify("stop the music app", agentBusy: true),
                    .steer("stop the music app"), "only bare stop commands stop")
        expectEqual(VoiceSteering.classify("   ", agentBusy: true), .request(""), "blank ignored")
    }

    suite("Keyboard map") {
        expectEqual(KeyCodeMap.code(for: "return"), 36, "return")
        expectEqual(KeyCodeMap.code(for: "Escape"), 53, "escape")
        expectEqual(KeyCodeMap.code(for: "a"), 0, "a")
        expectEqual(KeyCodeMap.code(for: "space"), 49, "space")
        expect(KeyCodeMap.code(for: "not-a-key") == nil, "unknown key is nil")

        let flags = KeyCodeMap.flags(for: ["cmd", "shift"])
        expect(flags.contains(.maskCommand), "cmd flag")
        expect(flags.contains(.maskShift), "shift flag")
        expect(!flags.contains(.maskAlternate), "no alt flag")
        expect(KeyCodeMap.flags(for: ["alt"]).contains(.maskAlternate), "alt alias")
        expect(KeyCodeMap.flags(for: ["opt"]).contains(.maskAlternate), "opt alias")
        expect(KeyCodeMap.flags(for: ["fn"]).contains(.maskSecondaryFn), "fn flag")
        expect(KeyCodeMap.flags(for: ["nonsense"]).isEmpty, "unknown modifier ignored")
    }

    suite("Settings") {
        let defaults = AppSettings()
        expectEqual(defaults.llm.reasoning, "medium", "default reasoning")
        expectEqual(defaults.llm.maxContextTokens, 64_000, "default context")
        expectEqual(defaults.jev.model, "jev-latest", "default jev")
        expect(!defaults.jev.baseURL.isEmpty, "jev base url set")
        expect(!defaults.onboardingDone, "onboarding not done")

        var custom = AppSettings()
        custom.llm.model = "custom-model"
        custom.llm.maxContextTokens = 12_345
        custom.llm.reasoning = "high"
        custom.jev.model = "jev-1.16.0"
        custom.showBadges = false
        custom.onboardingDone = true

        if let data = try? JSONEncoder().encode(custom),
           let restored = try? JSONDecoder().decode(AppSettings.self, from: data) {
            expectEqual(restored.llm.model, "custom-model", "round-trip model")
            expectEqual(restored.llm.maxContextTokens, 12_345, "round-trip context")
            expectEqual(restored.llm.reasoning, "high", "round-trip reasoning")
            expectEqual(restored.jev.model, "jev-1.16.0", "round-trip jev")
            expect(restored.showBadges == false, "round-trip badges")
            expect(restored.onboardingDone, "round-trip onboarding")
        } else {
            expect(false, "settings failed to encode/decode")
        }
    }

    suite("Run state") {
        expect(!RunState.idle.isBusy, "idle")
        expect(RunState.thinking.isBusy, "thinking")
        expect(RunState.acting("Click").isBusy, "acting")
        expect(!RunState.finished("Done.").isBusy, "finished")
        expect(!RunState.failed("Oops").isBusy, "failed")
    }

    suite("Tokens + vocabulary") {
        expectEqual(TokenEstimator.estimate(""), 1, "empty estimate")
        expectEqual(TokenEstimator.estimate(String(repeating: "a", count: 400)), 101, "400 chars")
        expectEqual(ToolName.allCases.count, 16, "tool count")
        expectEqual(ToolName(rawValue: "open_app"), .openApp, "snake-case raw value")
        expect(ToolName(rawValue: "shell") == nil, "closed vocabulary")
        expectEqual(ToolName(rawValue: "click"), .click, "click parses")
        expectEqual(ToolName.parse("open_app"), .openApp, "open_app parses")
        expectEqual(ToolName.parse("openApp"), .openApp, "openApp parses")
        expectEqual(ToolName.parse("Open App"), .openApp, "spaced form parses")
        expectEqual(ToolName.parse("open_url"), nil, "unknown stays unknown")
        expectEqual(ToolName(rawValue: "new_window"), .newWindow, "new_window raw value")
        expectEqual(ToolName(rawValue: "menu_item"), .menuItem, "menu_item raw value")
        expectEqual(ToolName(rawValue: "media"), .media, "media raw value")
        expectEqual(ToolName(rawValue: "drag"), .drag, "drag raw value")
        expectEqual(ToolName(rawValue: "annotate"), .annotate, "annotate raw value")
        expectEqual(ToolName.parse("New Window"), .newWindow, "spaced new_window")
    }

    suite("Decision defaults") {
        let decision = JevDecision(action: .wait)
        expectEqual(decision.action, .wait, "action")
        expect(decision.target == nil, "no target")
        expectEqual(decision.doneProbability, 0, "no done probability")
        expectEqual(decision.inputTokens, 0, "no tokens")
    }
}
