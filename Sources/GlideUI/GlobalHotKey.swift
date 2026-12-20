import Carbon.HIToolbox
import Foundation

private var globalHotKeyHandler: (() -> Void)?

private func hotKeyEventCallback(_ call: EventHandlerCallRef?,
                                 _ event: EventRef?,
                                 _ userData: UnsafeMutableRawPointer?) -> OSStatus {
    globalHotKeyHandler?()
    return noErr
}

public final class GlobalHotKey {
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private let action: () -> Void

    /// ⌥Space by default.
    /// ⌥⌘. — the "stop everything" chord.
    public static let stopChord = (keyCode: UInt32(kVK_ANSI_Period),
                                   modifiers: UInt32(optionKey | cmdKey))

    public init(keyCode: UInt32 = UInt32(kVK_Space),
                modifiers: UInt32 = UInt32(optionKey),
                action: @escaping () -> Void) {
        self.action = action

        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                      eventKind: UInt32(kEventHotKeyPressed))
        globalHotKeyHandler = { [weak self] in self?.action() }

        InstallEventHandler(GetApplicationEventTarget(), hotKeyEventCallback, 1,
                            &eventType, nil, &handlerRef)

        let hotKeyID = EventHotKeyID(signature: OSType(0x474C4445), id: 1)  // 'GLDE'
        RegisterEventHotKey(keyCode, modifiers, hotKeyID,
                            GetApplicationEventTarget(), 0, &hotKeyRef)
    }

    public func invalidate() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let handlerRef { RemoveEventHandler(handlerRef) }
        hotKeyRef = nil; handlerRef = nil
        globalHotKeyHandler = nil
    }

    deinit { invalidate() }
}
