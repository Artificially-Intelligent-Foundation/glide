import MetalKit

/// Near-3D chromatic liquid metal. Onboarding step one only.
public final class LiquidMetalView: MTKView {
    private var renderer: MetalRenderer?

    public init() {
        super.init(frame: .zero, device: MTLCreateSystemDefaultDevice())
        colorPixelFormat = .bgra8Unorm
        framebufferOnly = true
        isPaused = false
        enableSetNeedsDisplay = false
        preferredFramesPerSecond = 120
        clearColor = MTLClearColorMake(0.04, 0.04, 0.045, 1)
        translatesAutoresizingMaskIntoConstraints = false
        if let device, let renderer = MetalRenderer(device: device) {
            self.renderer = renderer
            delegate = renderer
        }
    }

    required init(coder: NSCoder) { fatalError("init(coder:) is not used") }
}
