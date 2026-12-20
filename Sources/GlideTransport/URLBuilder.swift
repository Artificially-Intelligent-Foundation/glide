import Foundation

public enum URLBuilder {
    public static func endpoint(_ base: String, _ path: String) -> URL {
        var root = base.trimmingCharacters(in: .whitespacesAndNewlines)
        while root.hasSuffix("/") { root.removeLast() }
        var tail = path
        while tail.hasPrefix("/") { tail.removeFirst() }
        return URL(string: root + "/" + tail) ?? URL(string: "https://invalid.local")!
    }
}
