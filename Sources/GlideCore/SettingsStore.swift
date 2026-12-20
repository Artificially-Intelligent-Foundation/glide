import Combine
import Foundation

public final class SettingsStore: ObservableObject {
    public static let shared = SettingsStore()

    @Published public var settings: AppSettings

    public init() {
        self.settings = SettingsPersistence.load()
    }

    public func update(_ mutate: (inout AppSettings) -> Void) {
        var copy = settings
        mutate(&copy)
        settings = copy
        SettingsPersistence.save(copy)
    }

    public func persist() { SettingsPersistence.save(settings) }

    /// Fills in the API keys once the Keychain answers. Kept off the launch path
    /// so a consent prompt can never freeze the app.
    public var llm: LLMSettings { settings.llm }
    public var jev: JevSettings { settings.jev }
}
