import Foundation

public enum VoiceIntent: Equatable, Sendable {
    case stop
    case steer(String)
    case request(String)
}

/// Decides what a spoken line means while the pill is in call mode.
public enum VoiceSteering {
    static let stopPhrases: Set<String> = [
        "stop", "stop it", "stop that", "stop now", "cancel", "cancel that",
        "abort", "never mind", "nevermind", "forget it", "quit", "halt",
        "stop the agent", "stop working",
    ]

    public static func classify(_ text: String, agentBusy: Bool) -> VoiceIntent {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .request("") }

        let normalised = trimmed
            .lowercased()
            .trimmingCharacters(in: CharacterSet.punctuationCharacters.union(.whitespaces))
        if stopPhrases.contains(normalised) { return .stop }

        return agentBusy ? .steer(trimmed) : .request(trimmed)
    }
}
