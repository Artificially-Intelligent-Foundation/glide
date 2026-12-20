import CoreGraphics
import Foundation
import GlideCore
import ScreenCaptureKit

public final class ScreenCaptureService {
    public init() {}

    public func capture() async throws -> CapturedFrame {
        guard Permissions.hasScreenRecording else { throw CaptureError.denied }

        let content: SCShareableContent
        do {
            content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        } catch {
            throw CaptureError.failed(error.localizedDescription)
        }

        let ownBundle = Bundle.main.bundleIdentifier
        let ownWindows = content.windows.filter { window in
            guard let ownBundle else { return false }
            return window.owningApplication?.bundleIdentifier == ownBundle
        }

        let mainID = CGMainDisplayID()
        guard let display = content.displays.first(where: { $0.displayID == mainID })
                ?? content.displays.first else { throw CaptureError.noDisplay }

        let filter = SCContentFilter(display: display, excludingWindows: ownWindows)
        let configuration = SCStreamConfiguration()
        configuration.width = display.width
        configuration.height = display.height
        configuration.showsCursor = false
        configuration.captureResolution = .best
        configuration.pixelFormat = kCVPixelFormatType_32BGRA

        let image: CGImage
        do {
            image = try await SCScreenshotManager.captureImage(contentFilter: filter,
                                                              configuration: configuration)
        } catch {
            throw CaptureError.failed(error.localizedDescription)
        }

        let bounds = CGDisplayBounds(display.displayID)
        let size = bounds.width > 0 ? bounds.size
                                    : CGSize(width: display.width, height: display.height)
        return CapturedFrame(image: image, screenSize: size, displayID: display.displayID)
    }
}
