import CoreGraphics

public enum ImageScaler {
    public static func scaled(_ image: CGImage, maxWidth: Int) -> CGImage {
        guard image.width > maxWidth, maxWidth > 0 else { return image }
        let ratio = Double(maxWidth) / Double(image.width)
        let height = max(1, Int((Double(image.height) * ratio).rounded()))
        guard let context = CGContext(data: nil, width: maxWidth, height: height,
                                      bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
                                                  | CGBitmapInfo.byteOrder32Little.rawValue)
        else { return image }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: maxWidth, height: height))
        return context.makeImage() ?? image
    }
}
