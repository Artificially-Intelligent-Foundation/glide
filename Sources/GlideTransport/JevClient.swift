import Foundation
import GlideCore

/// TypeSafe "System One" decision model — typed questions in, typed answers out.
/// Providers differ only in how images travel, so the client tries the
/// configured dialect and then the other one.
public final class JevClient {
    private let settings: JevSettings
    private let http: HTTPClient

    /// Called once when the other dialect turns out to be the working one.
    public var onDialectDetected: ((JevImageDialect) -> Void)?

    public init(settings: JevSettings, timeout: TimeInterval = 90) {
        self.settings = settings
        self.http = HTTPClient(timeout: timeout)
    }

    public func decide(_ observation: Observation,
                       capabilities: JevCapabilities? = nil) async throws -> JevDecision {
        let resolved = capabilities ?? settings.capabilities
        let configured = settings.imageDialect

        do {
            return try await attempt(observation, capabilities: resolved, dialect: configured)
        } catch let error as APIError {
            guard resolved.sendsImages, JevClient.isShapeRejection(error) else { throw error }
            let alternative: JevImageDialect = configured == .assets ? .images : .assets
            let decision = try await attempt(observation, capabilities: resolved, dialect: alternative)
            onDialectDetected?(alternative)
            Log.info("jev: image dialect is \(alternative.rawValue)")
            return decision
        }
    }

    /// Low-level escape hatch used by the router and the probes.
    public func ask(state: Any, questions: [String: Any],
                    assets: [String: Any]? = nil,
                    images: [String]? = nil,
                    dialect: JevImageDialect = .assets) async throws -> [String: Any] {
        var body: [String: Any] = ["model": settings.model, "state": state, "questions": questions]
        if let assets { body["assets"] = assets }
        if let images { body["images"] = images }
        return try JevResponseParser.answers(from: await post(body, dialect: dialect))
    }

    /// Probe helper: attach the sample image in the requested dialect.
    public func askWithSampleImage(state: Any, questions: [String: Any],
                                   dialect: JevImageDialect) async throws -> [String: Any] {
        let base64 = EndpointProbe.sampleImageBase64
        switch dialect {
        case .assets:
            return try await ask(state: state, questions: questions,
                                 assets: ["img": ["type": "image", "format": "jpeg",
                                                  "data_base64": base64]],
                                 dialect: .assets)
        case .images:
            return try await ask(state: state, questions: questions,
                                 images: ["data:image/jpeg;base64," + base64],
                                 dialect: .images)
        }
    }

    // MARK: Internals

    private func attempt(_ observation: Observation,
                         capabilities: JevCapabilities,
                         dialect: JevImageDialect) async throws -> JevDecision {
        let body = JevRequestBuilder.body(observation: observation, model: settings.model,
                                          capabilities: capabilities, dialect: dialect)
        return try JevResponseParser.decision(from: await post(body, dialect: dialect))
    }

    public static func isShapeRejection(_ error: APIError) -> Bool {
        guard case .http(let code, let body) = error else { return false }
        guard code == 422 || code == 400 else { return false }
        let lower = body.lowercased()
        return lower.contains("image") || lower.contains("box") || lower.contains("asset")
            || lower.contains("unknown field") || lower.contains("extra")
    }

    private func post(_ body: [String: Any], dialect: JevImageDialect) async throws -> Any {
        let url = JevEndpoint.url(for: settings.baseURL)
        var headers: [String: String] = [:]
        if !settings.apiKey.isEmpty { headers["Authorization"] = "Bearer \(settings.apiKey)" }
        // The reference implementation requires this header for image questions.
        if dialect == .assets { headers["TypeSafe-Danger-Zone-Images"] = "true" }
        return try await http.postJSON(url, headers: headers, body: body)
    }
}
