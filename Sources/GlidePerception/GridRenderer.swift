import CoreGraphics
import Foundation
import GlideCore

public enum GridMode: Equatable {
    /// 100 pt coordinate grid, for models that answer `box`.
    case fine
    /// Labelled cells, for models that can see but cannot answer `box`.
    case coarse(CoarseGrid)
}

public enum GridRenderer {
    public static func compose(_ image: CGImage,
                               elements: [ElementInfo],
                               screenSize: CGSize,
                               showBadges: Bool,
                               mode: GridMode = .fine,
                               style: GridStyle = .default,
                               marker: CGPoint? = nil) -> CGImage {
        let width = image.width
        let height = image.height
        guard let context = CGContext(data: nil, width: width, height: height,
                                      bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
                                                  | CGBitmapInfo.byteOrder32Little.rawValue)
        else { return image }

        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        switch mode {
        case .fine:
            drawFineGrid(context, width: width, height: height, style: style)
        case .coarse(let grid):
            drawCoarseGrid(context, grid: grid, width: width, height: height, style: style)
        }

        if showBadges {
            drawBadges(context, elements: elements, screenSize: screenSize,
                       width: width, height: height, style: style)
        }
        if let marker { drawMarker(context, at: marker, screenSize: screenSize,
                                   width: width, height: height) }
        return context.makeImage() ?? image
    }

    // MARK: Fine grid

    private static func drawFineGrid(_ context: CGContext, width: Int, height: Int,
                                     style: GridStyle) {
        context.setStrokeColor(CGColor(gray: 1, alpha: style.lineAlpha))
        context.setLineWidth(1)
        let step = style.spacing

        var x: CGFloat = 0
        while x <= CGFloat(width) {
            context.move(to: CGPoint(x: x, y: 0))
            context.addLine(to: CGPoint(x: x, y: CGFloat(height)))
            x += step
        }
        var y: CGFloat = 0
        while y <= CGFloat(height) {
            context.move(to: CGPoint(x: 0, y: y))
            context.addLine(to: CGPoint(x: CGFloat(width), y: y))
            y += step
        }
        context.strokePath()

        var labelX: CGFloat = 0
        while labelX <= CGFloat(width) {
            TextDrawing.shadowed(context, "x=\(Int(labelX))",
                                 at: CGPoint(x: labelX + 3, y: CGFloat(height) - style.labelSize - 3),
                                 size: style.labelSize)
            labelX += step * 2
        }
        var labelY: CGFloat = 0
        while labelY <= CGFloat(height) {
            TextDrawing.shadowed(context, "y=\(Int(labelY))",
                                 at: CGPoint(x: 4, y: CGFloat(height) - labelY - style.labelSize - 3),
                                 size: style.labelSize)
            labelY += step * 2
        }
    }

    // MARK: Coarse grid

    private static func drawCoarseGrid(_ context: CGContext, grid: CoarseGrid,
                                       width: Int, height: Int, style: GridStyle) {
        let cellWidth = CGFloat(width) / CGFloat(grid.columns)
        let cellHeight = CGFloat(height) / CGFloat(grid.rows)

        context.setStrokeColor(CGColor(gray: 1, alpha: 0.30))
        context.setLineWidth(1.5)

        for column in 0...grid.columns {
            let x = CGFloat(column) * cellWidth
            context.move(to: CGPoint(x: x, y: 0))
            context.addLine(to: CGPoint(x: x, y: CGFloat(height)))
        }
        for row in 0...grid.rows {
            let y = CGFloat(row) * cellHeight
            context.move(to: CGPoint(x: 0, y: y))
            context.addLine(to: CGPoint(x: CGFloat(width), y: y))
        }
        context.strokePath()

        for row in 0..<grid.rows {
            for column in 0..<grid.columns {
                let label = "\(CoarseGrid.columnNamePublic(column))\(row + 1)"
                let x = CGFloat(column) * cellWidth + 6
                let y = CGFloat(height) - CGFloat(row) * cellHeight - cellHeight + 6
                TextDrawing.shadowed(context, label, at: CGPoint(x: x, y: y), size: 13)
            }
        }
    }

    // MARK: Last action marker

    private static func drawMarker(_ context: CGContext, at point: CGPoint,
                                   screenSize: CGSize, width: Int, height: Int) {
        guard screenSize.width > 0, screenSize.height > 0 else { return }
        let transform = PictureTransform(imageSize: CGSize(width: width, height: height),
                                         screenSize: screenSize)
        let p = transform.imagePoint(for: point)
        // CoreGraphics origin is bottom-left.
        let flipped = CGPoint(x: p.x, y: CGFloat(height) - p.y)

        context.setStrokeColor(CGColor(srgbRed: 1.0, green: 0.35, blue: 0.2, alpha: 0.95))
        context.setLineWidth(3)
        context.strokeEllipse(in: CGRect(x: flipped.x - 14, y: flipped.y - 14,
                                         width: 28, height: 28))
        context.setLineWidth(1.5)
        context.strokeEllipse(in: CGRect(x: flipped.x - 22, y: flipped.y - 22,
                                         width: 44, height: 44))
    }

    // MARK: Element badges

    private static func drawBadges(_ context: CGContext,
                                   elements: [ElementInfo],
                                   screenSize: CGSize,
                                   width: Int,
                                   height: Int,
                                   style: GridStyle) {
        guard screenSize.width > 0, screenSize.height > 0 else { return }
        let scaleX = CGFloat(width) / screenSize.width
        let scaleY = CGFloat(height) / screenSize.height

        for element in elements {
            let rect = element.frame
            guard rect.width > 2, rect.height > 2 else { continue }

            // AX frames are top-left origin; CoreGraphics is bottom-left.
            let x = rect.minX * scaleX
            let y = CGFloat(height) - (rect.maxY * scaleY)
            let w = rect.width * scaleX
            let h = rect.height * scaleY

            context.setStrokeColor(CGColor(srgbRed: 0.15, green: 0.85, blue: 0.95,
                                           alpha: style.badgeAlpha))
            context.setLineWidth(1.5)
            context.stroke(CGRect(x: x, y: y, width: w, height: h))

            let label = "#\(element.index)"
            let badgeWidth = CGFloat(label.count) * 7 + 8
            let badgeHeight: CGFloat = 14
            let badgeRect = CGRect(x: x, y: y + h - badgeHeight, width: badgeWidth, height: badgeHeight)

            context.setFillColor(CGColor(srgbRed: 0.05, green: 0.55, blue: 0.65, alpha: 0.92))
            context.fill(badgeRect)
            TextDrawing.draw(context, label,
                             at: CGPoint(x: badgeRect.minX + 4, y: badgeRect.minY + 3),
                             size: 10)
        }
    }
}
