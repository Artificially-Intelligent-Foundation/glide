import Foundation

enum SettingsPersistence {
    static let key = "glide.settings.v1"

    /// Launch path. Both reads are local and tiny, so this stays synchronous and
    /// the keys are present before any UI exists.
    static func load() -> AppSettings {
        var settings: AppSettings
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            settings = decoded
        } else {
            settings = AppSettings()
        }
        let secrets = SecretStore.load()
        settings.llm.apiKey = secrets.llm
        settings.jev.apiKey = secrets.jev
        return settings
    }

    static func save(_ settings: AppSettings) {
        var persisted = settings
        persisted.llm.apiKey = ""
        persisted.jev.apiKey = ""
        if let data = try? JSONEncoder().encode(persisted) {
            UserDefaults.standard.set(data, forKey: key)
        }
        SecretStore.save(.init(llm: settings.llm.apiKey, jev: settings.jev.apiKey))
    }

    static func loadSecrets() -> (llm: String, jev: String) {
        let secrets = SecretStore.load()
        return (secrets.llm, secrets.jev)
    }
}
