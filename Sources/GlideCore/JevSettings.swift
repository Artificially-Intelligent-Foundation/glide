import Foundation

public struct JevSettings: Codable, Equatable, Sendable {
    public var baseURL: String
    public var apiKey: String
    public var model: String
    public var sendsImages: Bool
    public var supportsBoxes: Bool
    public var usesWheel: Bool
    public var imageDialect: JevImageDialect

    public init(baseURL: String = "https://api.typesafe.ai/v1/systemone",
                apiKey: String = "",
                model: String = "jev-latest",
                sendsImages: Bool = true,
                supportsBoxes: Bool = true,
                usesWheel: Bool = true,
                imageDialect: JevImageDialect = .assets) {
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.model = model
        self.sendsImages = sendsImages
        self.supportsBoxes = supportsBoxes
        self.usesWheel = usesWheel
        self.imageDialect = imageDialect
    }

    enum CodingKeys: String, CodingKey {
        case baseURL, apiKey, model, sendsImages, supportsBoxes, usesWheel, imageDialect
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        baseURL = try container.decode(String.self, forKey: .baseURL)
        apiKey = try container.decodeIfPresent(String.self, forKey: .apiKey) ?? ""
        model = try container.decode(String.self, forKey: .model)
        sendsImages = try container.decodeIfPresent(Bool.self, forKey: .sendsImages) ?? true
        supportsBoxes = try container.decodeIfPresent(Bool.self, forKey: .supportsBoxes) ?? true
        usesWheel = try container.decodeIfPresent(Bool.self, forKey: .usesWheel) ?? true
        imageDialect = try container.decodeIfPresent(JevImageDialect.self, forKey: .imageDialect) ?? .assets
    }

    public var capabilities: JevCapabilities { JevCapabilities(settings: self) }
}
