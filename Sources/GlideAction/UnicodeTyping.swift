import CoreGraphics

public enum UnicodeTyping {
    /// Types arbitrary text without depending on the active keyboard layout.
    public static func type(_ text: String, chunkSize: Int = 20) {
        let units = Array(text.utf16)
        var index = 0
        while index < units.count {
            let slice = Array(units[index..<min(index + chunkSize, units.count)])
            post(slice)
            index += chunkSize
            usleep(4_000)
        }
    }

    private static func post(_ units: [UniChar]) {
        guard let down = CGEvent(keyboardEventSource: EventSource.hid, virtualKey: 0, keyDown: true),
              let up = CGEvent(keyboardEventSource: EventSource.hid, virtualKey: 0, keyDown: false)
        else { return }
        // The characters belong on the key-down event only. Sending them on key-up
        // too makes apps that read both insert the text twice.
        var buffer = units
        down.keyboardSetUnicodeString(stringLength: buffer.count, unicodeString: &buffer)
        down.post(tap: .cghidEventTap)
        usleep(2_000)
        up.post(tap: .cghidEventTap)
    }
}
