/// Vendors disagree about how images travel with a System One request.
/// - `assets`: placeholder scheme (`assets` map + a key referenced from `state`).
/// - `images`: top-level base64 array.
public enum JevImageDialect: String, Codable, Sendable, CaseIterable {
    case assets
    case images
}
