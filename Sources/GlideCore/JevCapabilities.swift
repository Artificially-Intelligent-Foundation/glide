/// What the configured Jev deployment can do. Older System One releases are
/// text only; some have images but no `box`; only recent ones do everything.
public struct JevCapabilities: Equatable, Sendable {
    public var sendsImages: Bool
    public var supportsBoxes: Bool
    public var usesWheel: Bool

    public init(sendsImages: Bool = true, supportsBoxes: Bool = true, usesWheel: Bool = true) {
        self.sendsImages = sendsImages
        self.supportsBoxes = sendsImages && supportsBoxes
        self.usesWheel = usesWheel
    }

    public init(settings: JevSettings) {
        self.init(sendsImages: settings.sendsImages,
                  supportsBoxes: settings.supportsBoxes,
                  usesWheel: settings.usesWheel)
    }

    /// Coarse grid makes sense only when the model can see the picture at all.
    public var usesCoarseGrid: Bool { sendsImages && !supportsBoxes }
}
