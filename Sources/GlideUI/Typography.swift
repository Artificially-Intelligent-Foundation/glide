import AppKit

/// Plus Jakarta Sans everywhere it fits; system fallback if a face is missing.
public enum Typography {
    static let regularFace = "PlusJakartaSans-Regular"
    static let mediumFace = "PlusJakartaSans-Medium"
    static let semiBoldFace = "PlusJakartaSans-SemiBold"

    /// Onboarding headline — SemiBold 600.
    public static func display(_ size: CGFloat) -> NSFont {
        NSFont(name: semiBoldFace, size: size) ?? .systemFont(ofSize: size, weight: .semibold)
    }

    public static func title(_ size: CGFloat) -> NSFont {
        NSFont(name: mediumFace, size: size) ?? .systemFont(ofSize: size, weight: .medium)
    }

    public static func body(_ size: CGFloat) -> NSFont {
        NSFont(name: regularFace, size: size) ?? .systemFont(ofSize: size)
    }

    public static func label(_ size: CGFloat) -> NSFont {
        NSFont(name: mediumFace, size: size) ?? .systemFont(ofSize: size, weight: .medium)
    }
}
