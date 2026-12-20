import Foundation
import GlideCore

public struct ProbeResult: Sendable {
    public let ok: Bool
    public let message: String
    /// nil when the probe could not determine it.
    public let supportsImages: Bool?
    public let supportsBoxes: Bool?
    public let dialect: JevImageDialect?

    public init(ok: Bool, message: String,
                supportsImages: Bool? = nil, supportsBoxes: Bool? = nil,
                dialect: JevImageDialect? = nil) {
        self.ok = ok
        self.message = message
        self.supportsImages = supportsImages
        self.supportsBoxes = supportsBoxes
        self.dialect = dialect
    }
}
