public struct LLMMessage: Sendable {
    public let role: String
    public let text: String

    public init(role: String, text: String) {
        self.role = role; self.text = text
    }

    public static func user(_ text: String) -> LLMMessage { .init(role: "user", text: text) }
    public static func assistant(_ text: String) -> LLMMessage { .init(role: "assistant", text: text) }
}
