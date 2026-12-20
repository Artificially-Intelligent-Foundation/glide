import CoreGraphics
public struct JevDecision: Sendable {
    public var action: ToolName
    public var actionConfidence: Double
    public var doneProbability: Double
    public var blockedProbability: Double
    public var effectProbability: Double
    public var todoDoneProbability: Double

    /// Precise grounding (Jev can answer `box`).
    public var target: Box?
    public var targetConfidence: Double
    public var field: Box?

    /// Fallback grounding when `box` is unavailable.
    public var targetElement: String?
    public var fieldElement: String?
    public var gridCell: String?
    public var appName: String?
    public var menuPath: String?
    public var mediaCommand: String?
    public var dragEnd: Box?
    public var dragEndElement: String?
    public var dragDirection: String?
    public var annotateKind: String?
    public var waitMilliseconds: Int?
    /// Set when the model named an action Glide does not implement.
    public var rawAction: String?

    public var swipeDirection: String?
    public var scrollDirection: String?
    public var keyName: String?
    public var functionKey: Int?
    public var inputTokens: Int

    public init(action: ToolName,
                actionConfidence: Double = 0,
                doneProbability: Double = 0,
                blockedProbability: Double = 0,
                effectProbability: Double = 0,
                todoDoneProbability: Double = 0,
                target: Box? = nil,
                targetConfidence: Double = 0,
                field: Box? = nil,
                targetElement: String? = nil,
                fieldElement: String? = nil,
                gridCell: String? = nil,
                appName: String? = nil,
                menuPath: String? = nil,
                mediaCommand: String? = nil,
                dragEnd: Box? = nil,
                dragEndElement: String? = nil,
                dragDirection: String? = nil,
                annotateKind: String? = nil,
                waitMilliseconds: Int? = nil,
                rawAction: String? = nil,
                swipeDirection: String? = nil,
                scrollDirection: String? = nil,
                keyName: String? = nil,
                functionKey: Int? = nil,
                inputTokens: Int = 0) {
        self.action = action
        self.actionConfidence = actionConfidence
        self.doneProbability = doneProbability
        self.blockedProbability = blockedProbability
        self.effectProbability = effectProbability
        self.todoDoneProbability = todoDoneProbability
        self.target = target
        self.targetConfidence = targetConfidence
        self.field = field
        self.targetElement = targetElement
        self.fieldElement = fieldElement
        self.gridCell = gridCell
        self.appName = appName
        self.menuPath = menuPath
        self.mediaCommand = mediaCommand
        self.dragEnd = dragEnd
        self.dragEndElement = dragEndElement
        self.dragDirection = dragDirection
        self.annotateKind = annotateKind
        self.waitMilliseconds = waitMilliseconds
        self.rawAction = rawAction
        self.swipeDirection = swipeDirection
        self.scrollDirection = scrollDirection
        self.keyName = keyName
        self.functionKey = functionKey
        self.inputTokens = inputTokens
    }

    /// Element id this decision points at, if any.
    public var elementHint: String? { targetElement }
}

extension Box {
    public static func box(for element: ElementInfo, in screen: CGSize) -> Box {
        guard screen.width > 0, screen.height > 0 else {
            return Box(top: 0, bottom: 1, left: 0, right: 1)
        }
        return Box(top: Double(element.frame.minY) / Double(screen.height),
                   bottom: Double(element.frame.maxY) / Double(screen.height),
                   left: Double(element.frame.minX) / Double(screen.width),
                   right: Double(element.frame.maxX) / Double(screen.width))
    }
}
