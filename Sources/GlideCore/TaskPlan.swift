public struct TaskPlan: Codable, Equatable, Sendable {
    public var items: [TodoItem]
    public var activeIndex: Int
    public var revision: Int

    public init(items: [TodoItem], activeIndex: Int = 0, revision: Int = 0) {
        self.items = items; self.activeIndex = activeIndex; self.revision = revision
    }

    public var active: TodoItem? {
        guard items.indices.contains(activeIndex) else { return nil }
        return items[activeIndex]
    }

    public var next: TodoItem? {
        let index = activeIndex + 1
        return items.indices.contains(index) ? items[index] : nil
    }

    public var isFinished: Bool { activeIndex >= items.count }

    public var progress: String { "\(min(activeIndex + 1, items.count))/\(items.count)" }

    public mutating func start() {
        guard items.indices.contains(activeIndex) else { return }
        items[activeIndex].state = .active
    }

    /// A visible change means progress; clear the attempt counter.
    public mutating func resetAttempts() {
        guard items.indices.contains(activeIndex) else { return }
        items[activeIndex].attempts = 0
    }

    public mutating func noteAttempt() {
        guard items.indices.contains(activeIndex) else { return }
        items[activeIndex].attempts += 1
    }

    /// Marks the active item complete and moves on.
    public mutating func completeActive() {
        guard items.indices.contains(activeIndex) else { return }
        items[activeIndex].state = .done
        activeIndex += 1
        start()
    }

    public mutating func markBlocked(_ reason: String) {
        guard items.indices.contains(activeIndex) else { return }
        items[activeIndex].state = .blocked
        items[activeIndex].success = reason
    }

    /// Replaces the active broad item with concrete steps, in place.
    public mutating func expandActive(with steps: [(text: String, success: String)]) {
        guard items.indices.contains(activeIndex), !steps.isEmpty else { return }
        let head = Array(items.prefix(activeIndex))
        let tail = Array(items.dropFirst(activeIndex + 1))
        let fresh = steps.enumerated().map { offset, step in
            TodoItem(id: activeIndex + offset, text: step.text, success: step.success)
        }
        items = head + fresh + tail
        revision += 1
        start()
    }

    /// Replaces everything from the active index onward.
    public mutating func replaceRemaining(with titles: [String], success: String) {
        let head = Array(items.prefix(activeIndex))
        let fresh = titles.enumerated().map { offset, title in
            TodoItem(id: head.count + offset, text: title, success: success)
        }
        items = head + fresh
        revision += 1
        start()
    }

    public static func single(_ request: String) -> TaskPlan {
        TaskPlan(items: [TodoItem(id: 0, text: request, success: request)])
    }
}
