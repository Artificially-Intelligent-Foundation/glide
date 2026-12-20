import Foundation
import GlideCore
import GlidePerception
import GlideTransport

extension Agent {
    func run(_ request: String) async {
        let jevSettings = settings.settings.jev
        let capabilities = JevCapabilities(settings: jevSettings)
        let jev = JevClient(settings: jevSettings)
        jev.onDialectDetected = { [weak self] dialect in
            self?.settings.update { $0.jev.imageDialect = dialect }
        }
        let llm = OpenAICompatibleClient(settings: settings.settings.llm)
        let badges = settings.settings.showBadges

        var plan = TaskPlan(items: [TodoItem(id: 0, text: request, success: request)])
        plan.start()
        var goal = request
        var lastActions: [String] = []
        var step = 0

        var screenChanged = true
        var lastMarker: CGPoint?
        var previousAction: ToolName?
        var monitorInFlight = false

        state = .thinking

        guard !jevSettings.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            finish("Add a Jev API key in Settings.", failed: true)
            return
        }
        if settings.settings.llm.apiKey.isEmpty == false {
            // Planner only runs for multi-step work.
        }

        var bundle: ObservationBundle
        do {
            bundle = try await builder.build(request: request, goal: goal, steer: nil, step: 0,
                                             lastActions: [], screenChanged: true,
                                             todoActive: plan.active, todoNext: plan.next?.text,
                                             todoProgress: plan.progress, lastMarker: nil,
                                             showBadges: badges,
                                             includeImage: capabilities.sendsImages,
                                             coarseGrid: capabilities.usesCoarseGrid)
            let simple = (try? await Router.isSimple(request: request,
                                                     focus: bundle.observation.focus,
                                                     jev: jev)) ?? true
            if !simple {
                let planned = try await Planner.plan(request: request,
                                                     focus: bundle.observation.focus,
                                                     llm: llm)
                plan = planned
                startMonitor(plan: plan, goal: goal, steps: lastActions,
                             image: bundle.observation.imageJPEG, llm: llm)
            }
        } catch {
            finish(error.localizedDescription, failed: true)
            return
        }

        while !cancelled {
            if plan.isFinished {
                finish("Done.", failed: false)
                return
            }

            // A broad subtask is split into concrete steps the first time it is reached.
            if let active = plan.active, active.isBroad, active.attempts == 0,
               active.state == .active {
                if let steps = try? await Planner.expand(subtask: active, request: request,
                                                         focus: bundle.observation.focus,
                                                         done: plan.items.filter {
                                                             $0.state == .done
                                                         }.map(\.text),
                                                         llm: llm),
                   !steps.isEmpty {
                    plan.expandActive(with: steps)
                    Log.event("todo", "expanded “\(active.text)” → "
                             + steps.map(\.text).joined(separator: " → "))
                    do {
                        bundle = try await builder.build(
                            request: request, goal: goal, steer: steer, step: step,
                            lastActions: lastActions, screenChanged: false,
                            todoActive: plan.active, todoNext: plan.next?.text,
                            todoProgress: plan.progress, lastMarker: lastMarker,
                            showBadges: badges,
                            includeImage: capabilities.sendsImages,
                            coarseGrid: capabilities.usesCoarseGrid)
                    } catch {
                        finish(error.localizedDescription, failed: true)
                        return
                    }
                    continue
                } else {
                    // Could not split it; work on it directly.
                    plan.noteAttempt()
                }
            }

            let before = bundle.observation.screenFingerprint

            if let replacement = pendingReplan {
                pendingReplan = nil
                plan.replaceRemaining(with: replacement,
                                      success: "The step is visibly complete.")
                Log.event("todo", "replanned: \(replacement.joined(separator: " → "))")
                do {
                    bundle = try await builder.build(
                        request: request, goal: goal, steer: steer, step: step,
                        lastActions: lastActions, screenChanged: false,
                        todoActive: plan.active, todoNext: plan.next?.text,
                        todoProgress: plan.progress, lastMarker: lastMarker,
                        showBadges: badges,
                        includeImage: capabilities.sendsImages,
                        coarseGrid: capabilities.usesCoarseGrid)
                } catch {
                    finish(error.localizedDescription, failed: true)
                    return
                }
                continue
            }

            if let incoming = pendingSteer {
                steer = incoming
                pendingSteer = nil
                steerAge = 0
            }

            let decideStarted = CFAbsoluteTimeGetCurrent()
            var decision: JevDecision
            do {
                decision = try await jev.decide(bundle.observation, capabilities: capabilities)
            } catch {
                finish(error.localizedDescription, failed: true)
                return
            }
            if cancelled { return }
            Log.event("timing", String(format: "decide %.0f ms",
                                       (CFAbsoluteTimeGetCurrent() - decideStarted) * 1000))

            // The fast model is unsure: let the vision LLM pick from the same ids.
            if needsAdvice(decision) {
                if let advice = await LLMAdvisor.decide(request: request, todo: plan.active,
                                                        progress: plan.progress,
                                                        elements: bundle.observation.elements,
                                                        lastActions: lastActions,
                                                        image: bundle.observation.imageJPEG,
                                                        llm: llm) {
                    decision = advice
                }
            }

            if let raw = decision.rawAction {
                finish("The model asked for “\(raw)”, which Glide doesn’t have.", failed: true)
                return
            }

            // Completion is verified per todo item, not voted on globally.
            if decision.todoDoneProbability >= 0.8 || decision.action == .done {
                Log.event("todo", "\(plan.progress) done: “\(plan.active?.text ?? "")” "
                         + "(\(plan.active?.attempts ?? 0) attempts)")
                plan.completeActive()
                if plan.isFinished { finish("Done.", failed: false); return }
                lastMarker = nil
                do {
                    bundle = try await builder.build(
                        request: request, goal: goal, steer: steer, step: step,
                        lastActions: lastActions, screenChanged: false,
                        todoActive: plan.active, todoNext: plan.next?.text,
                        todoProgress: plan.progress, lastMarker: nil,
                        showBadges: badges,
                        includeImage: capabilities.sendsImages,
                        coarseGrid: capabilities.usesCoarseGrid)
                } catch {
                    finish(error.localizedDescription, failed: true)
                    return
                }
                continue
            }

            if decision.action == .ask {
                await verifyNow(plan: plan, goal: goal, steps: lastActions,
                                image: bundle.observation.imageJPEG, llm: llm)
                continue
            }

            let intent = IntentDescription.friendly(for: decision,
                                                    elements: bundle.observation.elements)
            let point = overlayPoint(for: decision, bundle: bundle)

            state = .acting(intent)
            observer?.agentWillPerform(intent, at: point)
            try? await Task.sleep(nanoseconds: 60_000_000)

            let escalate = previousAction == .scroll && decision.effectProbability < 0.35
            let started = CFAbsoluteTimeGetCurrent()
            let result = await executor.execute(decision, bundle: bundle, goal: goal,
                                                request: request, recentSteps: lastActions,
                                                llm: llm,
                                                escalateScroll: escalate,
                                                wheelAllowed: capabilities.usesWheel)
            let elapsed = Int((CFAbsoluteTimeGetCurrent() - started) * 1000)
            previousAction = decision.action
            // The executor may have snapped to a control's centre; show where it
            // really landed, not where the raw box pointed.
            if let actual = result.point, let shown = point, actual != shown {
                observer?.agentWillPerform(intent, at: actual)
            } else if let actual = result.point, point == nil {
                observer?.agentWillPerform(intent, at: actual)
            }
            observer?.agentDidCompleteStep(intent, milliseconds: elapsed)
            Log.event("step", "\(plan.progress) \(intent) → \(result.text) (\(elapsed)ms)")

            plan.noteAttempt()
            lastMarker = result.point ?? point
            lastActions.append("\(intent) → \(result.text)")
            if lastActions.count > 12 { lastActions.removeFirst() }
            step += 1

            if interruptRequested {
                interruptRequested = false
                lastActions.append("Interrupted by the user.")
            }
            if cancelled { return }

            // Re-plan when an item keeps failing, or every 6 steps.
            let stuck = (plan.active?.attempts ?? 0) >= 3
            if !monitorInFlight, stuck || step % 6 == 0 {
                monitorInFlight = true
                startMonitor(plan: plan, goal: goal, steps: lastActions,
                             image: bundle.observation.imageJPEG, llm: llm)
            }

            steerAge += 1
            if steerAge > 3 { steer = nil }

            // Let the picture settle before re-observing, so the next decision is
            // not made on a frame caught mid-animation.
            _ = await ScreenWatcher.shared.waitUntilSettled(timeout: 0.8)
            do {
                bundle = try await builder.build(
                    request: request, goal: goal, steer: steer, step: step,
                    lastActions: lastActions, screenChanged: screenChanged,
                    todoActive: plan.active, todoNext: plan.next?.text,
                    todoProgress: plan.progress, lastMarker: lastMarker,
                    showBadges: badges,
                    includeImage: capabilities.sendsImages,
                    coarseGrid: capabilities.usesCoarseGrid)
            } catch {
                finish(error.localizedDescription, failed: true)
                return
            }
            screenChanged = bundle.observation.screenFingerprint != before
            if screenChanged {
                plan.resetAttempts()
                Log.event("todo", "screen changed — attempts reset")
            } else {
                Log.event("todo", "screen unchanged — attempt \(plan.active?.attempts ?? 0)")
            }
            try? await Task.sleep(nanoseconds: 120_000_000)
        }
    }

    private func needsAdvice(_ decision: JevDecision) -> Bool {
        if decision.action == .wait || decision.action == .done { return false }
        if decision.actionConfidence < 0.55 { return true }
        if decision.action == .click, decision.targetElement == nil, decision.target == nil { return true }
        return false
    }

    /// Where the overlay should point: the box when there is one, otherwise the
    /// centre of the element Jev chose (element-only deployments).
    private func overlayPoint(for decision: JevDecision, bundle: ObservationBundle) -> CGPoint? {
        if let box = decision.target ?? decision.field {
            return PictureTransform(imageSize: bundle.observation.imageSize,
                                    screenSize: bundle.observation.screenSize).point(for: box)
        }
        if let id = decision.targetElement ?? decision.fieldElement,
           let element = bundle.observation.elements.first(where: { $0.id == id }) {
            return CGPoint(x: element.frame.midX, y: element.frame.midY)
        }
        return nil
    }

    // MARK: Monitor

    func startMonitor(plan: TaskPlan, goal: String, steps: [String],
                      image: Data, llm: OpenAICompatibleClient) {
        guard monitorTask == nil else { return }
        let snapshot = plan
        let recent = Array(steps.suffix(6))
        monitorTask = Task { [weak self] in
            let verdict = (try? await Monitor.review(plan: snapshot, goal: goal,
                                                     recentSteps: recent,
                                                     image: image, llm: llm)) ?? .proceed
            guard let self, !Task.isCancelled else { return }
            self.apply(verdict, goal: goal)
            self.monitorTask = nil
        }
    }

    func verifyNow(plan: TaskPlan, goal: String, steps: [String],
                   image: Data, llm: OpenAICompatibleClient) async {
        let verdict = (try? await Monitor.review(plan: plan, goal: goal,
                                                 recentSteps: steps,
                                                 image: image, llm: llm)) ?? .proceed
        apply(verdict, goal: goal)
    }

    private func apply(_ verdict: Verdict, goal: String) {
        switch verdict {
        case .proceed:
            break
        case .replan(let items, let reason):
            guard !items.isEmpty else { return }
            Log.event("todo", "replan requested: \(reason) → \(items.joined(separator: " → "))")
            pendingReplan = items
        case .blocked(let reason):
            finish(reason.isEmpty ? "Stopped." : reason, failed: true)
        }
    }
}
