import AppKit
import Carbon
import ApplicationServices
import CoreGraphics

public enum Permissions {
    public static var hasScreenRecording: Bool { CGPreflightScreenCaptureAccess() }
    public static var hasAccessibility: Bool { AXIsProcessTrusted() }
    public static var hasEverything: Bool { hasScreenRecording && hasAccessibility }

    /// Secure input blocks synthetic keystrokes by design (password fields).
    public static var hasSecureInput: Bool { IsSecureEventInputEnabled() }

    public static func requestScreenRecording() { _ = CGRequestScreenCaptureAccess() }

    public static func requestAccessibility() {
        AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    public static func openScreenRecordingSettings() { open("ScreenCapture") }
    public static func openAccessibilitySettings() { open("Accessibility") }

    private static func open(_ pane: String) {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_\(pane)")
        else { return }
        NSWorkspace.shared.open(url)
    }
}
