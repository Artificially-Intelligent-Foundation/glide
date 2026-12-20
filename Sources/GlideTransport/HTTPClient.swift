import GlideCore
import Foundation

public struct HTTPClient {
    public var timeout: TimeInterval

    public init(timeout: TimeInterval = 180) { self.timeout = timeout }

    public func postJSON(_ url: URL, headers: [String: String], body: [String: Any]) async throws -> Any {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        for (key, value) in headers where !value.isEmpty {
            request.setValue(value, forHTTPHeaderField: key)
        }
        guard JSONSerialization.isValidJSONObject(body) else {
            throw APIError.decode("request body is not serialisable")
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let started = CFAbsoluteTimeGetCurrent()
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw APIError.network(error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse else {
            throw APIError.network("no HTTP response")
        }
        let ms = Int((CFAbsoluteTimeGetCurrent() - started) * 1000)
        Log.event("http", "POST \(url.path) -> \(http.statusCode) \(ms)ms \(data.count)B")
        guard (200..<300).contains(http.statusCode) else {
            throw APIError.http(http.statusCode, String(data: data, encoding: .utf8) ?? "")
        }
        do {
            return try JSONSerialization.jsonObject(with: data)
        } catch {
            throw APIError.decode("invalid JSON")
        }
    }
}
