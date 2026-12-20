import AppKit
import GlideCore

/// Restarts the app in place, for the macOS case where a Screen Recording grant
/// only takes effect after relaunch.
public enum RelaunchService {
    public static func restart() {
        let path = Bundle.main.bundleURL.path
        guard !path.isEmpty, path.hasSuffix(".app") else {
            Log.warn("Relaunch skipped: running outside an app bundle")
            NSApp.terminate(nil)
            return
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", "sleep 0.5; open \"\(path)\""]
        try? process.run()
        NSApp.terminate(nil)
    }
}
