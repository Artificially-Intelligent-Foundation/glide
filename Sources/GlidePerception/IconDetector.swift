import CoreGraphics
import CoreML
import Foundation
import GlideCore

/// Icon-level UI detector (YOLO, single class "icon", MIT weights).
/// Finds tappable glyphs and buttons that neither the accessibility tree nor
/// OCR can name.
public final class IconDetector {
    public struct Reading: Sendable {
        public let frame: CGRect      // screen points, top-left origin
        public let confidence: Double
    }

    public static let shared = IconDetector()

    private var model: MLModel?
    private let lock = NSLock()
    private let inputSize = 640
    private let confidenceFloor: Double = 0.3

    private init() {
        load()
    }

    /// Forces the model to compile and load at launch, so the first step is not
    /// the one that pays for it.
    public func warmUp() {}

    private func load() {
        // Ships in the app bundle's Resources; SPM cannot compile CoreML without
        // Xcode's coremlc, so the model is compiled on first use instead.
        guard let url = Bundle.main.url(forResource: "IconDetect", withExtension: "mlpackage") else {
            Log.warn("IconDetect.mlpackage missing from bundle")
            return
        }
        do {
            let compiled = try MLModel.compileModel(at: url)
            let configuration = MLModelConfiguration()
            configuration.computeUnits = .all
            model = try MLModel(contentsOf: compiled, configuration: configuration)
            Log.info("icon detector loaded")
        } catch {
            Log.warn("icon detector failed to load: \(error.localizedDescription)")
        }
    }

    public func detect(in image: CGImage, screenSize: CGSize, limit: Int = 60) -> [Reading] {
        guard let model, screenSize.width > 0, screenSize.height > 0 else { return [] }
        guard let pixels = pixelBuffer(from: image) else { return [] }

        lock.lock()
        defer { lock.unlock() }

        let input: MLFeatureProvider
        do {
            input = try MLDictionaryFeatureProvider(dictionary: [
                "image": MLFeatureValue(pixelBuffer: pixels),
                "iouThreshold": MLFeatureValue(double: 0.5),
                "confidenceThreshold": MLFeatureValue(double: confidenceFloor),
            ])
        } catch {
            return []
        }

        guard let output = try? model.prediction(from: input),
              let confidence = output.featureValue(for: "confidence")?.multiArrayValue,
              let coordinates = output.featureValue(for: "coordinates")?.multiArrayValue
        else { return [] }

        let count = confidence.shape.last?.intValue ?? 0
        let rows = coordinates.shape.first?.intValue ?? 0
        guard count > 0, rows > 0 else { return [] }

        var readings: [Reading] = []
        for index in 0..<rows {
            guard let shape = confidence.shape as? [NSNumber], shape.count >= 2 else { break }
            let columns = shape[1].intValue
            let score = confidence[[NSNumber(value: index), NSNumber(value: 0)]].doubleValue
            guard score >= confidenceFloor else {
                _ = columns
                continue
            }
            let x = coordinates[[NSNumber(value: index), NSNumber(value: 0)]].doubleValue
            let y = coordinates[[NSNumber(value: index), NSNumber(value: 1)]].doubleValue
            let w = coordinates[[NSNumber(value: index), NSNumber(value: 2)]].doubleValue
            let h = coordinates[[NSNumber(value: index), NSNumber(value: 3)]].doubleValue
            guard w > 0, h > 0 else { continue }

            // Coordinates are normalised centre-x, centre-y, width, height.
            let frame = CGRect(x: (x - w / 2) * screenSize.width,
                               y: (y - h / 2) * screenSize.height,
                               width: w * screenSize.width,
                               height: h * screenSize.height)
            readings.append(Reading(frame: frame, confidence: score))
            if readings.count >= limit { break }
        }

        Log.event("icon", "detected \(readings.count)")
        return readings
    }

    // MARK: Pixel buffer

    private func pixelBuffer(from image: CGImage) -> CVPixelBuffer? {
        var buffer: CVPixelBuffer?
        let attributes: [String: Any] = [
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
        ]
        let status = CVPixelBufferCreate(kCFAllocatorDefault, inputSize, inputSize,
                                         kCVPixelFormatType_32BGRA, attributes as CFDictionary,
                                         &buffer)
        guard status == kCVReturnSuccess, let pixelBuffer = buffer else { return nil }

        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }

        guard let context = CGContext(data: CVPixelBufferGetBaseAddress(pixelBuffer),
                                      width: inputSize, height: inputSize,
                                      bitsPerComponent: 8,
                                      bytesPerRow: CVPixelBufferGetBytesPerRow(pixelBuffer),
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
                                                  | CGBitmapInfo.byteOrder32Little.rawValue)
        else { return nil }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: inputSize, height: inputSize))
        return pixelBuffer
    }
}
