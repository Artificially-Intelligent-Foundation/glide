import Foundation

public enum TokenEstimator {
    /// Cheap, deliberately conservative estimate: ~4 characters per token.
    public static func estimate(_ text: String) -> Int { max(1, text.count / 4 + 1) }

    public static func estimate(messages: [(role: String, text: String)]) -> Int {
        messages.reduce(0) { $0 + estimate($1.text) + 4 }
    }
}
