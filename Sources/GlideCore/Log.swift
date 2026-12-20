import Foundation

public enum Log {
    nonisolated(unsafe) public static var isEnabled = true

    public static func info(_ message: String) { write("info", message) }
    public static func warn(_ message: String) { write("warn", message) }
    public static func error(_ message: String) { write("error", message) }

    /// High-volume, structured events: input, AX, HTTP. File only.
    public static func event(_ category: String, _ message: String) {
        let stamp = timestamp()
        FileLog.shared.write("\(stamp) [\(category)] \(message)")
    }

    private static func write(_ level: String, _ message: String) {
        let stamp = timestamp()
        FileLog.shared.write("\(stamp) [\(level)] \(message)")
        guard isEnabled else { return }
        FileHandle.standardError.write(Data("[\(stamp)] \(level) \(message)\n".utf8))
    }

    private static let formatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static func timestamp() -> String { formatter.string(from: Date()) }
}
