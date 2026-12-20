import CoreGraphics

public enum FunctionKeys {
    static let codes: [CGKeyCode] = [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111]

    public static func press(_ index: Int) {
        guard index >= 1, index <= codes.count else { return }
        KeyboardEvents.press(code: codes[index - 1], flags: .maskSecondaryFn)
    }
}
