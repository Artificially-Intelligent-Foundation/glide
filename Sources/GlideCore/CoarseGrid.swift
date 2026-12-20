import CoreGraphics

/// Coarse click grid used when Jev can read a screenshot but cannot answer `box`
/// questions. The model picks a labelled cell and the click lands on its centre.
public struct CoarseGrid: Equatable, Sendable {
    public let columns: Int
    public let rows: Int

    public init(columns: Int, rows: Int) {
        self.columns = max(1, columns)
        self.rows = max(1, rows)
    }

    public static let standard = CoarseGrid(columns: 8, rows: 6)

    public var cellLabels: [String] {
        var labels: [String] = []
        for row in 0..<rows {
            for column in 0..<columns {
                labels.append("\(CoarseGrid.columnName(column))\(row + 1)")
            }
        }
        return labels
    }

    public func rect(for label: String) -> Box? {
        let upper = label.uppercased()
        var letters = ""
        var digits = ""
        for character in upper {
            if character.isLetter { letters.append(character) }
            else if character.isNumber { digits.append(character) }
        }
        guard !letters.isEmpty, let row = Int(digits), row >= 1, row <= rows else { return nil }

        var column = 0
        for character in letters {
            guard let ascii = character.asciiValue, ascii >= 65, ascii <= 90 else { return nil }
            column = column * 26 + Int(ascii - 64)
        }
        column -= 1
        guard column >= 0, column < columns else { return nil }

        let width = 1.0 / Double(columns)
        let height = 1.0 / Double(rows)
        return Box(top: Double(row - 1) * height,
                   bottom: Double(row) * height,
                   left: Double(column) * width,
                   right: Double(column + 1) * width)
    }

    public static func columnNamePublic(_ index: Int) -> String { columnName(index) }

    static func columnName(_ index: Int) -> String {
        var value = index + 1
        var name = ""
        while value > 0 {
            let remainder = (value - 1) % 26
            name = String(UnicodeScalar(UInt8(65 + remainder))) + name
            value = (value - 1) / 26
        }
        return name
    }
}
