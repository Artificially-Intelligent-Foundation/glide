import Foundation

/// Something drawn over the screen for the user — never part of the model's view.
public struct Annotation: Equatable, Sendable {
    public enum Kind: String, Sendable {
        case label
        case ring
    }

    public let id: UUID
    public let kind: Kind
    /// Normalised screen box (0…1), same space as `Box`.
    public let rect: Box
    public let text: String

    public init(kind: Kind, rect: Box, text: String, id: UUID = UUID()) {
        self.id = id
        self.kind = kind
        self.rect = rect
        self.text = text
    }
}

/// In-memory list the overlay draws. Annotations fade on their own.
public final class AnnotationStore {
    public static let shared = AnnotationStore()

    public private(set) var items: [Annotation] = []
    public var onChange: (() -> Void)?
    public var lifetime: TimeInterval = 9

    private init() {}

    public func add(_ annotation: Annotation) {
        items.append(annotation)
        onChange?()
        let id = annotation.id
        DispatchQueue.main.asyncAfter(deadline: .now() + lifetime) { [weak self] in
            self?.remove(id)
        }
    }

    public func remove(_ id: UUID) {
        let before = items.count
        items.removeAll { $0.id == id }
        if items.count != before { onChange?() }
    }

    public func clear() {
        guard !items.isEmpty else { return }
        items.removeAll()
        onChange?()
    }
}
