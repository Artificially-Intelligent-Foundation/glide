import Foundation

public enum CaptureError: Error, LocalizedError {
    case noDisplay
    case denied
    case failed(String)

    public var errorDescription: String? {
        switch self {
        case .noDisplay: return "No display available."
        case .denied: return "Screen Recording is off."
        case .failed(let message): return message
        }
    }
}
