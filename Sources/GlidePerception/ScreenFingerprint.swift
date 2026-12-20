import CoreGraphics

/// 32×32 grayscale average hash. Cheap, and it survives re-encoding.
public enum ScreenFingerprint {
    public static func of(_ image: CGImage) -> UInt64 {
        let size = 32
        var pixels = [UInt8](repeating: 0, count: size * size)
        guard let context = CGContext(data: &pixels, width: size, height: size,
                                      bitsPerComponent: 8, bytesPerRow: size,
                                      space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return 0 }
        context.interpolationQuality = .low
        context.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))

        var total = 0
        for pixel in pixels { total += Int(pixel) }
        let mean = total / pixels.count

        var hash: UInt64 = 0xcbf29ce484222325
        for (index, pixel) in pixels.enumerated() where index < 64 {
            let bit: UInt64 = pixel > mean ? 1 : 0
            hash = (hash ^ bit) &* 0x100000001b3
        }
        return hash
    }
}
