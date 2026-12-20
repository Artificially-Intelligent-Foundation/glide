import Foundation

public enum APIError: Error, LocalizedError {
    case http(Int, String)
    case decode(String)
    case network(String)
    case invalidURL(String)

    public var errorDescription: String? {
        switch self {
        case .http(let code, let body):
            let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
            return "HTTP \(code)\(trimmed.isEmpty ? "" : ": \(trimmed.prefix(200))")"
        case .decode(let message): return "Bad response: \(message)"
        case .network(let message): return message
        case .invalidURL(let url): return "Invalid URL: \(url)"
        }
    }
}
