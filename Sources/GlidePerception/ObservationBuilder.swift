import AppKit
import CoreGraphics
import Foundation
import GlideCore

public final class ObservationBuilder {
    private let captureService: ScreenCaptureService
    private let accessibility: AccessibilityService
    private let menuBar = MenuBarReader()
    private let maxImageWidth: Int

    public init(captureService: ScreenCaptureService = ScreenCaptureService(),
                accessibility: AccessibilityService = AccessibilityService(),
                maxImageWidth: Int = 1280) {
        self.captureService = captureService
        self.accessibility = accessibility
        self.maxImageWidth = maxImageWidth
    }

    public func build(request: String,
                      goal: String,
                      steer: String?,
                      step: Int,
                      lastActions: [String],
                      screenChanged: Bool,
                      todoActive: TodoItem?,
                      todoNext: String?,
                      todoProgress: String,
                      lastMarker: CGPoint?,
                      showBadges: Bool,
                      includeImage: Bool = true,
                      coarseGrid: Bool = false) async throws -> ObservationBundle {
        let expected = CGDisplayBounds(CGMainDisplayID()).size
        let service = accessibility
        let snapshotTask = Task.detached(priority: .userInitiated) {
            service.snapshot(limit: 120, screenSize: expected)
        }
        let watched = ScreenWatcher.shared.latestSnapshot()
        let frame: CapturedFrame
        if let watched {
            frame = CapturedFrame(image: watched.image, screenSize: watched.screenSize,
                                  displayID: CGMainDisplayID())
        } else {
            frame = try await captureService.capture()
        }
        let settled = watched?.settled ?? true
        var snapshot = await snapshotTask.value
        snapshot = mergeOCR(into: snapshot, frame: frame)
        snapshot = mergeIcons(into: snapshot, frame: frame)
        let ranked = ElementRanker.rank(snapshot.elements, query: request + " " + goal, limit: 60)
        snapshot = AccessibilitySnapshot(focus: snapshot.focus, appName: snapshot.appName,
                                         windowTitle: snapshot.windowTitle,
                                         elements: ranked, refs: snapshot.refs,
                                         screenSize: snapshot.screenSize)

        var jpeg = Data()
        var imageSize = CGSize.zero
        var grid: CoarseGrid?
        var fingerprint: UInt64 = 0

        if includeImage {
            let image = frame.image
            let screen = frame.screenSize
            let elements = snapshot.elements
            let width = maxImageWidth
            let coarse = coarseGrid
            let badges = showBadges
            let marker = lastMarker
            let rendered: (Data, CGSize, UInt64)? = await Task.detached(priority: .userInitiated) {
                let scaled = ImageScaler.scaled(image, maxWidth: width)
                let mode: GridMode = coarse ? .coarse(.standard) : .fine
                let composed = GridRenderer.compose(scaled,
                                                    elements: elements,
                                                    screenSize: screen,
                                                    showBadges: badges,
                                                    mode: mode,
                                                    marker: marker)
                guard let encoded = ImageEncoder.jpeg(composed) else { return nil }
                return (encoded, CGSize(width: composed.width, height: composed.height),
                        ScreenFingerprint.of(composed))
            }.value
            guard let rendered else {
                throw CaptureError.failed("Could not encode the screen image.")
            }
            jpeg = rendered.0
            imageSize = rendered.1
            fingerprint = rendered.2
            grid = coarseGrid ? .standard : nil
        }

        let observation = Observation(
            request: request,
            goal: goal,
            steer: steer,
            step: step,
            lastActions: Array(lastActions.suffix(3)),
            screenChanged: screenChanged,
            screenFingerprint: fingerprint,
            screenSettled: settled,
            todoActive: todoActive,
            todoNext: todoNext,
            todoProgress: todoProgress,
            todoAttempts: todoActive?.attempts ?? 0,
            focus: snapshot.focus,
            appName: snapshot.appName,
            windowTitle: snapshot.windowTitle,
            backgroundApps: ObservationBuilder.backgroundApps(excluding: snapshot.appName),
            cursor: CGEvent(source: nil)?.location ?? .zero,
            elements: snapshot.elements,
            imageJPEG: jpeg,
            imageSize: imageSize,
            screenSize: frame.screenSize,
            grid: grid,
            apps: AppCatalog.suggestions(for: "\(request) \(goal)").map(\.name),
            menuItems: menuBar.items(limit: 80).filter(\.enabled).map(\.path),
            lastMarker: lastMarker
        )
        return ObservationBundle(observation: observation, snapshot: snapshot)
    }

    /// Adds Vision OCR text as extra candidates. They carry no AX element, so a
    /// press falls back to a click on their centre.
    private func mergeOCR(into snapshot: AccessibilitySnapshot,
                          frame: CapturedFrame) -> AccessibilitySnapshot {
        guard !snapshot.elements.isEmpty || snapshot.screenSize.width > 0 else { return snapshot }
        let readings = OCRReader.read(frame.image, screenSize: frame.screenSize)
        guard !readings.isEmpty else { return snapshot }

        var elements = snapshot.elements
        var next = elements.count
        for reading in readings {
            let text = reading.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard text.count > 1 else { continue }
            // Skip text already covered by an AX label in roughly the same place.
            let duplicate = elements.contains { existing in
                existing.source == "ax" && !existing.label.isEmpty
                    && existing.label.caseInsensitiveCompare(text) == .orderedSame
                    && existing.frame.insetBy(dx: -8, dy: -8).intersects(reading.frame)
            }
            if duplicate { continue }
            elements.append(ElementInfo(index: next, role: "Text", label: text, value: "",
                                        frame: reading.frame, isTextField: false,
                                        isEnabled: true, source: "ocr"))
            next += 1
            if next > 180 { break }
        }
        return AccessibilitySnapshot(focus: snapshot.focus, appName: snapshot.appName,
                                     windowTitle: snapshot.windowTitle,
                                     elements: elements, refs: snapshot.refs,
                                     screenSize: snapshot.screenSize)
    }

    /// Adds icon-level boxes for controls neither AX nor OCR can name.
    private func mergeIcons(into snapshot: AccessibilitySnapshot,
                            frame: CapturedFrame) -> AccessibilitySnapshot {
        let readings = IconDetector.shared.detect(in: frame.image, screenSize: frame.screenSize,
                                                  limit: 40)
        guard !readings.isEmpty else { return snapshot }

        var elements = snapshot.elements
        var next = elements.count
        for reading in readings {
            // Skip a box that already contains a named control.
            let covered = elements.contains { existing in
                existing.source == "ax" && !existing.label.isEmpty
                    && existing.frame.intersects(reading.frame)
            }
            if covered { continue }
            elements.append(ElementInfo(index: next, role: "Icon", label: "icon", value: "",
                                        frame: reading.frame, isTextField: false,
                                        isEnabled: true, source: "icon"))
            next += 1
            if next > 200 { break }
        }
        return AccessibilitySnapshot(focus: snapshot.focus, appName: snapshot.appName,
                                     windowTitle: snapshot.windowTitle,
                                     elements: elements, refs: snapshot.refs,
                                     screenSize: snapshot.screenSize)
    }

    static func backgroundApps(excluding frontmost: String, limit: Int = 8) -> [String] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap(\.localizedName)
            .filter { $0.caseInsensitiveCompare(frontmost) != .orderedSame }
            .uniqued()
            .prefix(limit)
            .map { $0 }
    }
}

private extension Array where Element == String {
    func uniqued() -> [String] {
        var seen = Set<String>()
        return filter { seen.insert($0.lowercased()).inserted }
    }
}
