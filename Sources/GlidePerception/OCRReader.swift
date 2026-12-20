import CoreGraphics
import Foundation
import GlideCore
import Vision

/// Reads visible text with Apple's on-device Vision OCR. Controls that the
/// accessibility tree does not expose — canvas, images, some web views — still
/// become nameable candidates this way.
public enum OCRReader {
    public struct Reading: Sendable {
        public let text: String
        public let frame: CGRect     // screen points, top-left origin
        public let confidence: Float
    }

    public static func read(_ image: CGImage, screenSize: CGSize, limit: Int = 60) -> [Reading] {
        guard screenSize.width > 0, screenSize.height > 0 else { return [] }

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false

        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        do {
            try handler.perform([request])
        } catch {
            Log.warn("ocr failed: \(error.localizedDescription)")
            return []
        }

        guard let observations = request.results as? [VNRecognizedTextObservation] else { return [] }
        let imageWidth = CGFloat(image.width)
        let imageHeight = CGFloat(image.height)
        let scaleX = screenSize.width / max(imageWidth, 1)
        let scaleY = screenSize.height / max(imageHeight, 1)

        var readings: [Reading] = []
        // `limit` keeps the tail bounded without relying on maximumObservations.
        for observation in observations {
            guard let candidate = observation.topCandidates(1).first,
                  candidate.confidence >= 0.4 else { continue }
            let box = observation.boundingBox
            let frame = CGRect(x: box.origin.x * imageWidth * scaleX,
                               y: (1.0 - box.origin.y - box.height) * imageHeight * scaleY,
                               width: box.width * imageWidth * scaleX,
                               height: box.height * imageHeight * scaleY)
            readings.append(Reading(text: candidate.string, frame: frame,
                                    confidence: candidate.confidence))
            if readings.count >= limit { break }
        }
        return readings
    }
}
