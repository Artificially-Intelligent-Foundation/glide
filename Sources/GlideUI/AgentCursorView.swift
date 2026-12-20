import AppKit

/// The agent's pointer. Deliberately distinct from the system cursor and drawn
/// on a click-through overlay so the real pointer stays the user's.
public final class AgentCursorView: NSView {
    private let ring = CAShapeLayer()
    private let dot = CAShapeLayer()
    private let ripple = CAShapeLayer()
    private let label = CATextLayer()

    private let ringSize: CGFloat = 22
    private let dotSize: CGFloat = 5
    private let labelOffset: CGFloat = 22

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.masksToBounds = false
        build()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    public override func hitTest(_ point: NSPoint) -> NSView? { nil }

    private func build() {
        for shape in [ripple, ring, dot] {
            shape.opacity = 0
            shape.actions = ["position": NSNull(), "opacity": NSNull(),
                             "path": NSNull(), "transform": NSNull()]
            layer?.addSublayer(shape)
        }

        ring.path = CGPath(ellipseIn: CGRect(x: -ringSize / 2, y: -ringSize / 2,
                                             width: ringSize, height: ringSize), transform: nil)
        ring.strokeColor = NSColor.white.withAlphaComponent(0.92).cgColor
        ring.fillColor = .clear
        ring.lineWidth = 1.6
        ring.shadowColor = NSColor.black.cgColor
        ring.shadowOpacity = 0.45
        ring.shadowRadius = 3
        ring.shadowOffset = .zero

        dot.path = CGPath(ellipseIn: CGRect(x: -dotSize / 2, y: -dotSize / 2,
                                            width: dotSize, height: dotSize), transform: nil)
        dot.fillColor = NSColor.white.cgColor

        ripple.path = CGPath(ellipseIn: CGRect(x: -ringSize / 2, y: -ringSize / 2,
                                               width: ringSize, height: ringSize), transform: nil)
        ripple.strokeColor = NSColor.white.cgColor
        ripple.fillColor = .clear
        ripple.lineWidth = 1

        label.string = "Glide"
        label.font = CTFontCreateWithName("PlusJakartaSans-Medium" as CFString, 9, nil)
        label.fontSize = 9
        label.alignmentMode = .center
        label.foregroundColor = NSColor.white.withAlphaComponent(0.85).cgColor
        label.bounds = CGRect(x: 0, y: 0, width: 60, height: 12)
        label.opacity = 0
        label.actions = ["position": NSNull(), "opacity": NSNull()]
        layer?.addSublayer(label)
    }

    public func setVisible(_ visible: Bool) {
        CATransaction.begin()
        CATransaction.setAnimationDuration(Theme.standard)
        ring.opacity = visible ? 1 : 0
        dot.opacity = visible ? 1 : 0
        label.opacity = visible ? 1 : 0
        CATransaction.commit()
    }

    /// `point` is in view coordinates with the origin at the bottom-left.
    public func move(to point: CGPoint, animated: Bool) {
        CATransaction.begin()
        CATransaction.setAnimationDuration(animated ? Theme.standard : 0)
        CATransaction.setAnimationTimingFunction(Theme.curve)
        ring.position = point
        dot.position = point
        label.position = CGPoint(x: point.x, y: point.y + labelOffset)
        CATransaction.commit()
    }

    public func pulse(at point: CGPoint) {
        ripple.position = point
        ripple.opacity = 1
        ripple.transform = CATransform3DMakeScale(1, 1, 1)

        let scale = CABasicAnimation(keyPath: "transform.scale")
        scale.fromValue = 1
        scale.toValue = 2.6
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0.9
        fade.toValue = 0
        let group = CAAnimationGroup()
        group.animations = [scale, fade]
        group.duration = 0.6
        group.timingFunction = Theme.curve
        ripple.add(group, forKey: "pulse")
        ripple.opacity = 0
    }
}
