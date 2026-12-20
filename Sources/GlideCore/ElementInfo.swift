import CoreGraphics

public struct ElementInfo: Sendable {
    public let index: Int
    public let role: String
    public let label: String
    public let value: String
    public let frame: CGRect        // screen points, top-left origin
    public let isTextField: Bool
    public let isEnabled: Bool
    /// "ax" for the accessibility tree, "ocr" for Vision text, "icon" for the detector.
    public let source: String
    /// Stable across frames: same role + label + place keeps the same id, so the
    /// model can refer to what it already clicked.
    public let id: String

    public init(index: Int, role: String, label: String, value: String,
                frame: CGRect, isTextField: Bool, isEnabled: Bool,
                source: String = "ax") {
        self.index = index; self.role = role; self.label = label; self.value = value
        self.frame = frame; self.isTextField = isTextField; self.isEnabled = isEnabled
        self.source = source
        self.id = ElementInfo.stableID(role: role, label: label, frame: frame, source: source)
    }

    public var spokenName: String {
        if !label.isEmpty { return label }
        if !value.isEmpty { return value }
        return role.replacingOccurrences(of: "AX", with: "")
    }

    static func stableID(role: String, label: String, frame: CGRect, source: String) -> String {
        // Quantise the frame so a few points of jitter does not change the id.
        let text = "\(source)|\(role)|\(label.lowercased())|"
            + "\(Int(frame.midX / 8))|\(Int(frame.midY / 8))"
        var hash: UInt64 = 1469598103934665603
        for byte in text.utf8 {
            hash = (hash ^ UInt64(byte)) &* 1099511628211
        }
        return String(format: "%06x", hash & 0xFFFFFF)
    }
}
