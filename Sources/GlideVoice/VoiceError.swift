import Foundation

public enum VoiceError: Error, LocalizedError {
    case microphoneDenied
    case noInputDevice
    case converterUnavailable
    case engineFailed(String)
    case modelFailed(String)

    public var errorDescription: String? {
        switch self {
        case .microphoneDenied: return "Microphone access is off."
        case .noInputDevice: return "No microphone."
        case .converterUnavailable: return "Unsupported audio format."
        case .engineFailed(let message): return message
        case .modelFailed(let message): return message
        }
    }
}
