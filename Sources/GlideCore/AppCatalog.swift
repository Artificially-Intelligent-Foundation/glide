import AppKit
import Foundation

/// Native app launching, so Jev never has to open Spotlight and type.
public enum AppCatalog {
    public struct App: Equatable, Sendable {
        public let name: String
        public let path: String
    }

    private static var cached: [App] = []
    private static let lock = NSLock()

    public static func installed() -> [App] {
        lock.lock(); defer { lock.unlock() }
        if !cached.isEmpty { return cached }

        let roots = [
            "/Applications",
            "/System/Applications",
            "/System/Applications/Utilities",
            "/System/Library/CoreServices",
            NSHomeDirectory() + "/Applications",
        ]
        var seen = Set<String>()
        var apps: [App] = []

        for root in roots {
            let contents = (try? FileManager.default.contentsOfDirectory(atPath: root)) ?? []
            for entry in contents where entry.hasSuffix(".app") {
                let name = String(entry.dropLast(4))
                guard !seen.contains(name.lowercased()) else { continue }
                seen.insert(name.lowercased())
                apps.append(App(name: name, path: root + "/" + entry))
            }
        }
        cached = apps.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        return cached
    }

    /// Only apps the request actually names. Filling the shortlist with whatever
    /// is installed alphabetically is how random apps get opened.
    public static func suggestions(for goal: String, limit: Int = 12) -> [App] {
        let all = installed()
        let lower = goal.lowercased()
        var out: [App] = []
        var seen = Set<String>()

        let matched = all.filter { lower.contains($0.name.lowercased()) }
            .sorted { $0.name.count > $1.name.count }
        for app in matched {
            let key = app.name.lowercased()
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            out.append(app)
            if out.count >= limit { break }
        }
        return out
    }

    public static func find(_ name: String) -> App? {
        let target = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !target.isEmpty else { return nil }
        let all = installed()
        if let exact = all.first(where: { $0.name.lowercased() == target }) { return exact }
        return all.first { $0.name.lowercased().hasPrefix(target) || target.hasPrefix($0.name.lowercased()) }
    }

    /// Launches, or brings forward if it is already running, then **verifies** it
    /// actually became frontmost. macOS activation can silently fail.
    public static func open(named name: String) -> (ok: Bool, message: String) {
        guard let app = find(name) else { return (false, "Couldn’t find “\(name)”.") }

        if isFrontmost(app) { return (true, "\(app.name) is already in front.") }

        let url = URL(fileURLWithPath: app.path)
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true

        let running = NSWorkspace.shared.runningApplications.first {
            $0.bundleURL?.standardizedFileURL == url.standardizedFileURL
        }

        if let running {
            running.activate(options: [.activateAllWindows])
        } else {
            let semaphore = DispatchSemaphore(value: 0)
            NSWorkspace.shared.openApplication(at: url, configuration: configuration) { _, _ in
                semaphore.signal()
            }
            _ = semaphore.wait(timeout: .now() + 5)
        }

        if waitForFrontmost(app, timeout: 0.6) { return (true, "Opened \(app.name).") }

        // One more attempt with the blunt tool.
        NSWorkspace.shared.open(url)
        if waitForFrontmost(app, timeout: 0.6) { return (true, "Opened \(app.name).") }

        return (false, "\(app.name) is open but macOS did not bring it to the front.")
    }

    public static func isFrontmost(_ app: App) -> Bool {
        let front = NSWorkspace.shared.frontmostApplication?.localizedName?.lowercased() ?? ""
        return front == app.name.lowercased()
    }

    private static func waitForFrontmost(_ app: App, timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if isFrontmost(app) { return true }
            usleep(60_000)
        }
        return false
    }
}
