import GlideCore
import AppKit
import CoreGraphics

/// Hardware media keys (play/pause, next, previous, mute, volume).
public enum MediaKeys {
    public enum Command: String, CaseIterable, Sendable {
        case playPause, next, previous, mute, volumeUp, volumeDown
    }

    private static let codes: [Command: Int32] = [
        .playPause: 16,   // NX_KEYTYPE_PLAY
        .next: 17,        // NX_KEYTYPE_NEXT
        .previous: 18,    // NX_KEYTYPE_PREVIOUS
        .mute: 7,         // NX_KEYTYPE_MUTE
        .volumeUp: 0,     // NX_KEYTYPE_SOUND_UP
        .volumeDown: 1,   // NX_KEYTYPE_SOUND_DOWN
    ]

    public static func press(_ command: Command) {
        guard let code = codes[command] else { return }
        Log.event("input", "media \(command.rawValue)")
        post(code, down: true)
        usleep(8_000)
        post(code, down: false)
    }

    private static func post(_ code: Int32, down: Bool) {
        let flags = Int((code << 16) | (down ? 0x0A00 : 0x0B00))
        guard let event = NSEvent.otherEvent(with: .systemDefined,
                                             location: .zero,
                                             modifierFlags: [],
                                             timestamp: 0,
                                             windowNumber: 0,
                                             context: nil,
                                             subtype: 8,
                                             data1: flags,
                                             data2: -1) else { return }
        event.cgEvent?.post(tap: .cghidEventTap)
    }
}
