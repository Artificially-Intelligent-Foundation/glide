import GlideCore

public enum ContextWindow {
    /// Drops the oldest messages until the conversation fits inside the budget.
    /// The newest message always survives.
    public static func trim(_ messages: [LLMMessage], system: String, maxTokens: Int) -> [LLMMessage] {
        let budget = max(512, maxTokens) - TokenEstimator.estimate(system) - 64
        guard budget > 0 else { return Array(messages.suffix(1)) }

        var kept: [LLMMessage] = []
        var used = 0
        for message in messages.reversed() {
            let cost = TokenEstimator.estimate(message.text) + 4
            if used + cost > budget, !kept.isEmpty { break }
            kept.append(message)
            used += cost
        }
        return kept.reversed()
    }
}
