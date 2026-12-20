import Foundation
import GlideCore

/// Any server that speaks `POST {base}/chat/completions`.
public final class OpenAICompatibleClient {
    private let settings: LLMSettings
    private let http: HTTPClient

    public init(settings: LLMSettings, timeout: TimeInterval = 180) {
        self.settings = settings
        self.http = HTTPClient(timeout: timeout)
    }

    public func complete(system: String,
                         messages: [LLMMessage],
                         imageJPEG: Data? = nil) async throws -> String {
        let trimmed = ContextWindow.trim(messages, system: system,
                                         maxTokens: settings.maxContextTokens)
        let body = LLMRequestBuilder.body(settings: settings, system: system,
                                          messages: trimmed, imageJPEG: imageJPEG)
        let url = LLMEndpoint.url(for: settings.baseURL)
        let root = try await http.postJSON(url, headers: headers, body: body)
        return try LLMResponseParser.text(from: root)
    }

    private var headers: [String: String] {
        var h: [String: String] = [:]
        if !settings.apiKey.isEmpty { h["Authorization"] = "Bearer \(settings.apiKey)" }
        return h
    }
}
