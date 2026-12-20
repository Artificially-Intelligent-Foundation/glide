import CoreText
import Foundation
import GlideCore

/// Registers the bundled Plus Jakarta Sans faces once per process.
public enum FontLoader {
    private static var didRegister = false
    private static let faces = [
        "PlusJakartaSans-Regular",
        "PlusJakartaSans-Medium",
        "PlusJakartaSans-SemiBold",
    ]

    public static func register() {
        guard !didRegister else { return }
        didRegister = true
        for face in faces {
            guard let url = Bundle.module.url(forResource: face, withExtension: "ttf",
                                              subdirectory: "Fonts")
                    ?? Bundle.module.url(forResource: face, withExtension: "ttf") else {
                Log.warn("Missing font \(face)")
                continue
            }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    public static func isAvailable(_ postScriptName: String) -> Bool {
        NSFont(name: postScriptName, size: 12) != nil
    }
}

import AppKit
