import CoreGraphics
import Foundation

public struct Observation: Sendable {
    public var request: String
    public var goal: String
    public var steer: String?
    public var step: Int
    public var lastActions: [String]
    public var screenChanged: Bool
    /// Cheap perceptual fingerprint of the picture, compared step to step.
    public var screenFingerprint: UInt64
    /// True when the last two frames were nearly identical.
    public var screenSettled: Bool

    /// The one todo item the model should be working on right now.
    public var todoActive: TodoItem?
    public var todoNext: String?
    public var todoProgress: String
    public var todoAttempts: Int

    public var focus: String
    public var appName: String
    public var windowTitle: String
    public var backgroundApps: [String]
    public var cursor: CGPoint
    public var capturedAt: Date

    public var elements: [ElementInfo]
    public var imageJPEG: Data
    public var imageSize: CGSize
    public var screenSize: CGSize
    public var grid: CoarseGrid?
    public var apps: [String]
    public var menuItems: [String]
    /// Where the previous action landed, drawn into the picture.
    public var lastMarker: CGPoint?

    public init(request: String,
                goal: String,
                steer: String? = nil,
                step: Int,
                lastActions: [String] = [],
                screenChanged: Bool = true,
                screenFingerprint: UInt64 = 0,
                screenSettled: Bool = true,
                todoActive: TodoItem? = nil,
                todoNext: String? = nil,
                todoProgress: String = "",
                todoAttempts: Int = 0,
                focus: String = "",
                appName: String = "",
                windowTitle: String = "",
                backgroundApps: [String] = [],
                cursor: CGPoint = .zero,
                elements: [ElementInfo] = [],
                imageJPEG: Data = Data(),
                imageSize: CGSize = .zero,
                screenSize: CGSize = .zero,
                capturedAt: Date = Date(),
                grid: CoarseGrid? = nil,
                apps: [String] = [],
                menuItems: [String] = [],
                lastMarker: CGPoint? = nil) {
        self.request = request
        self.goal = goal
        self.steer = steer
        self.step = step
        self.lastActions = lastActions
        self.screenChanged = screenChanged
        self.screenFingerprint = screenFingerprint
        self.screenSettled = screenSettled
        self.todoActive = todoActive
        self.todoNext = todoNext
        self.todoProgress = todoProgress
        self.todoAttempts = todoAttempts
        self.focus = focus
        self.appName = appName
        self.windowTitle = windowTitle
        self.backgroundApps = backgroundApps
        self.cursor = cursor
        self.capturedAt = capturedAt
        self.elements = elements
        self.imageJPEG = imageJPEG
        self.imageSize = imageSize
        self.screenSize = screenSize
        self.grid = grid
        self.apps = apps
        self.menuItems = menuItems
        self.lastMarker = lastMarker
    }
}
