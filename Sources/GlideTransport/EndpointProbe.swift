import Foundation
import GlideCore

/// Probes a configured endpoint and works out what it can actually do, instead of
/// making the user guess which capability switches to flip.
public enum EndpointProbe {

    // A 4x4 JPEG. Tiny, but a real image, so a vision endpoint will accept it.
    static let sampleImageBase64 = "/9j/4AAQSkZJRgABAQAASABIAAD/4QBARXhpZgAATU0AKgAAAAgAAYdpAAQAAAABAAAAGgAAAAAAAqACAAQAAAABAAAABKADAAQAAAABAAAABAAAAAD/7QA4UGhvdG9zaG9wIDMuMAA4QklNBAQAAAAAAAA4QklNBCUAAAAAABDUHYzZjwCyBOmACZjs+EJ+/8AAEQgABAAEAwEiAAIRAQMRAf/EAB8AAAEFAQEBAQEBAAAAAAAAAAABAgMEBQYHCAkKC//EALUQAAIBAwMCBAMFBQQEAAABfQECAwAEEQUSITFBBhNRYQcicRQygZGhCCNCscEVUtHwJDNicoIJChYXGBkaJSYnKCkqNDU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6g4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfIycrS09TV1tfY2drh4uPk5ebn6Onq8fLz9PX29/j5+v/EAB8BAAMBAQEBAQEBAQEAAAAAAAABAgMEBQYHCAkKC//EALURAAIBAgQEAwQHBQQEAAECdwABAgMRBAUhMQYSQVEHYXETIjKBCBRCkaGxwQkjM1LwFWJy0QoWJDThJfEXGBkaJicoKSo1Njc4OTpDREVGR0hJSlNUVVZXWFlaY2RlZmdoaWpzdHV2d3h5eoKDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uLj5OXm5+jp6vLz9PX29/j5+v/bAEMAAgICAgICAwICAwQDAwMEBQQEBAQFBwUFBQUFBwgHBwcHBwcICAgICAgICAoKCgoKCgsLCwsLDQ0NDQ0NDQ0NDf/bAEMBAgICAwMDBgMDBg0JBwkNDQ0NDQ0NDQ0NDQ0NDQ0NDQ0NDQ0NDQ0NDQ0NDQ0NDQ0NDQ0NDQ0NDQ0NDQ0NDQ0NDf/dAAQAAf/aAAwDAQACEQMRAD8A+pKKKK/pQ/y/P//Z"

    // MARK: Jev

    public static func testJev(_ settings: JevSettings) async -> ProbeResult {
        guard !settings.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return ProbeResult(ok: false, message: "Add an API key first.")
        }
        let client = JevClient(settings: settings, timeout: 25)

        // 1. image + box, in whichever dialect the endpoint speaks
        for dialect in [settings.imageDialect, settings.imageDialect == .assets ? .images : .assets] {
            if let _ = try? await client.askWithSampleImage(state: imageState(dialect),
                                                            questions: boxQuestions(dialect),
                                                            dialect: dialect) {
                let label = dialect == .images ? "images array" : "assets map"
                return ProbeResult(ok: true, message: "Images and boxes (\(label))",
                                   supportsImages: true, supportsBoxes: true, dialect: dialect)
            }
            if let _ = try? await client.askWithSampleImage(state: imageState(dialect),
                                                            questions: textQuestions("Is this an image?"),
                                                            dialect: dialect) {
                let label = dialect == .images ? "images array" : "assets map"
                return ProbeResult(ok: true, message: "Images only — no boxes (\(label))",
                                   supportsImages: true, supportsBoxes: false, dialect: dialect)
            }
        }
        // 3. text only
        if let _ = try? await client.ask(state: "ping", questions: textQuestions("Is this text?")) {
            return ProbeResult(ok: true, message: "Text only — no screenshots",
                               supportsImages: false, supportsBoxes: false)
        }
        return ProbeResult(ok: false, message: lastErrorDescription(settings))
    }

    // MARK: LLM

    public static func testLLM(_ settings: LLMSettings) async -> ProbeResult {
        guard !settings.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return ProbeResult(ok: false, message: "Add an API key first.")
        }
        let client = OpenAICompatibleClient(settings: settings, timeout: 25)
        do {
            let reply = try await client.complete(system: "Reply with the single word: ok",
                                                  messages: [.user("ping")])
            let trimmed = reply.trimmingCharacters(in: .whitespacesAndNewlines)
            return ProbeResult(ok: true, message: trimmed.isEmpty ? "Connected" : "Connected — \(trimmed.prefix(24))")
        } catch {
            return ProbeResult(ok: false, message: short(error))
        }
    }

    // MARK: Payloads

    static func imageState(_ dialect: JevImageDialect) -> [String: Any] {
        ["note": "probe", "screen": dialect == .assets ? "img" : "the image"]
    }

    static func boxQuestions(_ dialect: JevImageDialect) -> [String: Any] {
        let where_ = dialect == .assets ? "`screen`" : "the image"
        return [
            "visible": ["type": "noul", "instructions": "Is there an image in \(where_)?"],
            "spot": ["type": "box", "instructions": "the brightest area of \(where_)"],
        ]
    }

    static func textQuestions(_ instruction: String) -> [String: Any] {
        ["answer": ["type": "noul", "instructions": instruction]]
    }

    static func short(_ error: Error) -> String {
        let text = error.localizedDescription
        return text.count > 120 ? String(text.prefix(120)) + "…" : text
    }

    static func lastErrorDescription(_ settings: JevSettings) -> String {
        "No response. Check the endpoint, key and model."
    }
}
