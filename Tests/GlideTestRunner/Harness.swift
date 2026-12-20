import Foundation

/// Minimal assertion harness: XCTest and swift-testing both need Xcode on this
/// machine, so the checks run as a plain executable.
var failures = 0
var checks = 0

func expect(_ condition: Bool, _ message: @autoclosure () -> String, line: Int = #line) {
    checks += 1
    guard !condition else { return }
    failures += 1
    FileHandle.standardError.write(Data("  ✗ line \(line): \(message())\n".utf8))
}

func expectEqual<T: Equatable>(_ lhs: T, _ rhs: T, _ message: @autoclosure () -> String = "",
                               line: Int = #line) {
    expect(lhs == rhs, "\(message()) — got \(lhs), expected \(rhs)", line: line)
}

func expectClose(_ lhs: Double, _ rhs: Double, tolerance: Double = 0.0001,
                 _ message: @autoclosure () -> String = "", line: Int = #line) {
    expect(abs(lhs - rhs) <= tolerance, "\(message()) — got \(lhs), expected \(rhs)", line: line)
}

func expectThrows(_ message: @autoclosure () -> String = "", line: Int = #line,
                  _ body: () throws -> Void) {
    do {
        try body()
        expect(false, "\(message()) — expected a thrown error", line: line)
    } catch {
        checks += 1
    }
}

func suite(_ name: String, _ body: () -> Void) {
    print("• \(name)")
    body()
}
