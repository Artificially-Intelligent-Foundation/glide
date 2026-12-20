import Foundation

/// API keys on disk, mode 0600.
///
/// A file rather than the Keychain: Keychain items are bound to the code
/// signature, so an ad-hoc signed build loses access whenever it is rebuilt.
/// A 0600 file survives rebuilds and cannot block the app at launch.
enum SecretStore {
    struct Secrets: Codable, Equatable {
        var llm: String
        var jev: String
    }

    static var directory: URL {
        let base = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Glide", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true,
                                                 attributes: [.posixPermissions: 0o700])
        return base
    }

    static var fileURL: URL { directory.appendingPathComponent("secrets.json") }

    static func load() -> Secrets {
        guard let data = try? Data(contentsOf: fileURL),
              let secrets = try? JSONDecoder().decode(Secrets.self, from: data)
        else { return Secrets(llm: "", jev: "") }
        return secrets
    }

    static func save(_ secrets: Secrets) {
        guard let data = try? JSONEncoder().encode(secrets) else { return }
        try? data.write(to: fileURL, options: [.atomic])
        try? FileManager.default.setAttributes([.posixPermissions: 0o600],
                                               ofItemAtPath: fileURL.path)
    }
}
