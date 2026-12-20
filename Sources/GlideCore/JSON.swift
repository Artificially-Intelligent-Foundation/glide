import Foundation

/// Tiny helpers for reading loosely-typed JSON produced by providers.
public enum JSON {
    public static func object(_ any: Any?) -> [String: Any]? { any as? [String: Any] }
    public static func array(_ any: Any?) -> [Any]? { any as? [Any] }
    public static func string(_ any: Any?) -> String? {
        if let s = any as? String { return s }
        if let n = any as? NSNumber { return n.stringValue }
        return nil
    }
    public static func double(_ any: Any?) -> Double? {
        if let d = any as? Double { return d }
        if let i = any as? Int { return Double(i) }
        if let n = any as? NSNumber { return n.doubleValue }
        if let s = any as? String { return Double(s) }
        return nil
    }
    public static func int(_ any: Any?) -> Int? {
        if let i = any as? Int { return i }
        if let d = any as? Double { return Int(d) }
        if let s = any as? String { return Int(s) }
        return nil
    }

    /// Walks a dotted path through nested dictionaries *and* arrays.
    public static func value(_ root: Any?, _ path: String) -> Any? {
        var current: Any? = root
        for part in path.split(separator: ".") {
            if let dict = current as? [String: Any] {
                current = dict[String(part)]
            } else if let array = current as? [Any], let index = Int(part),
                      array.indices.contains(index) {
                current = array[index]
            } else {
                return nil
            }
        }
        return current
    }

    public static func data(_ any: Any?) -> Data? {
        guard let any, JSONSerialization.isValidJSONObject(any) else { return nil }
        return try? JSONSerialization.data(withJSONObject: any)
    }

    /// Extracts the first JSON object/array found in a model reply.
    public static func decodeLoose(_ text: String) -> Any? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let d = trimmed.data(using: .utf8),
           let obj = try? JSONSerialization.jsonObject(with: d) { return obj }
        guard let start = trimmed.firstIndex(where: { $0 == "{" || $0 == "[" }) else { return nil }
        guard let end = trimmed.lastIndex(where: { $0 == "}" || $0 == "]" }) else { return nil }
        let slice = String(trimmed[start...end])
        guard let d = slice.data(using: .utf8) else { return nil }
        return try? JSONSerialization.jsonObject(with: d)
    }
}
