import CoreGraphics
import PuzzleCore

/// Maps board coordinates to the screen: `screen = board * scale + offset`.
public struct Camera: Equatable, Sendable {
    public var scale: CGFloat = 1
    public var offset: CGPoint = .zero

    public static let scaleRange: ClosedRange<CGFloat> = 0.02...8

    public init(scale: CGFloat = 1, offset: CGPoint = .zero) {
        self.scale = scale
        self.offset = offset
    }

    public func toScreen(_ point: CGPoint) -> CGPoint { point * scale + offset }
    public func toBoard(_ point: CGPoint) -> CGPoint { (point - offset) * (1 / scale) }

    /// Zooms while keeping the board point under `anchor` (a screen point) still.
    public func zoomed(by factor: CGFloat, around anchor: CGPoint) -> Camera {
        let fixed = toBoard(anchor)
        let newScale = min(max(scale * factor, Self.scaleRange.lowerBound), Self.scaleRange.upperBound)
        return Camera(scale: newScale, offset: anchor - fixed * newScale)
    }

    /// Frames `rect` (board units) inside a view of `size`, with a small border.
    public static func fitting(_ rect: CGRect, in size: CGSize, padding: CGFloat = 24) -> Camera {
        guard rect.width > 0, rect.height > 0, size.width > 0, size.height > 0 else { return Camera() }
        let available = CGSize(width: max(size.width - 2 * padding, 1), height: max(size.height - 2 * padding, 1))
        let scale = min(available.width / rect.width, available.height / rect.height)
        let offset = CGPoint(x: size.width / 2 - rect.midX * scale, y: size.height / 2 - rect.midY * scale)
        return Camera(scale: scale, offset: offset)
    }
}
