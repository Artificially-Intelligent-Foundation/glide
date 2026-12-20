import Foundation

public struct AppSettings: Codable, Equatable, Sendable {
    public var llm: LLMSettings
    public var jev: JevSettings
    public var showBadges: Bool
    public var onboardingDone: Bool
    /// Raw value of the last onboarding step, so a relaunch (for example the one
    /// macOS requires after granting Screen Recording) resumes where it left off.
    public var onboardingStep: Int
    /// Last dragged position of the pill, in screen coordinates.
    public var pillOrigin: [Double]?
    public var fileLogging: Bool

    public init(llm: LLMSettings = LLMSettings(),
                jev: JevSettings = JevSettings(),
                showBadges: Bool = true,
                onboardingDone: Bool = false,
                onboardingStep: Int = 0,
                pillOrigin: [Double]? = nil,
                fileLogging: Bool = true) {
        self.llm = llm
        self.jev = jev
        self.showBadges = showBadges
        self.onboardingDone = onboardingDone
        self.onboardingStep = onboardingStep
        self.pillOrigin = pillOrigin
        self.fileLogging = fileLogging
    }

    enum CodingKeys: String, CodingKey {
        case llm, jev, showBadges, onboardingDone, onboardingStep, pillOrigin, fileLogging
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        llm = try container.decode(LLMSettings.self, forKey: .llm)
        jev = try container.decode(JevSettings.self, forKey: .jev)
        showBadges = try container.decodeIfPresent(Bool.self, forKey: .showBadges) ?? true
        onboardingDone = try container.decodeIfPresent(Bool.self, forKey: .onboardingDone) ?? false
        onboardingStep = try container.decodeIfPresent(Int.self, forKey: .onboardingStep) ?? 0
        pillOrigin = try container.decodeIfPresent([Double].self, forKey: .pillOrigin)
        fileLogging = try container.decodeIfPresent(Bool.self, forKey: .fileLogging) ?? true
    }
}
