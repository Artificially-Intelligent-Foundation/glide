import Foundation

/// Jev endpoints come in several shapes: a bare host, a versioned base, or the
/// full decisions path. Accept all of them instead of blindly appending.
public enum JevEndpoint {
    public static func url(for baseURL: String) -> URL {
        var trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasSuffix("/") { trimmed.removeLast() }

        if trimmed.isEmpty { return URL(string: "https://invalid.local")! }

        let lower = trimmed.lowercased()
        if lower.hasSuffix("/systemone") {
            return URL(string: trimmed) ?? URL(string: "https://invalid.local")!
        }
        // `…/v1/decisions` is a full endpoint; a bare `…/decisions` is a base URL.
        if lower.hasSuffix("/decisions") {
            if lower.contains("/v1/") {
                return URL(string: trimmed) ?? URL(string: "https://invalid.local")!
            }
            return URL(string: trimmed + "/v1/systemone") ?? URL(string: "https://invalid.local")!
        }
        if lower.hasSuffix("/v1") {
            return URL(string: trimmed + "/systemone") ?? URL(string: "https://invalid.local")!
        }
        if lower.contains("/v1/") {
            return URL(string: trimmed) ?? URL(string: "https://invalid.local")!
        }
        return URLBuilder.endpoint(trimmed, "v1/systemone")
    }
}
