import CoreGraphics
import PuzzleCore

/// Builds the outline of a piece from the cut's edges.
public enum JigsawPath {
    /// Outline in piece-local coordinates: the body fills (0, 0, w, h) and the
    /// knobs reach outside it by up to `cut.knobMargin`.
    public static func path(for piece: Int, in cut: PuzzleCut) -> CGPath {
        let w = cut.pieceSize.width, h = cut.pieceSize.height
        let topLeft = CGPoint(x: 0, y: 0), topRight = CGPoint(x: w, y: 0)
        let bottomLeft = CGPoint(x: 0, y: h), bottomRight = CGPoint(x: w, y: h)
        let down = CGPoint(x: 0, y: 1), right = CGPoint(x: 1, y: 0)

        let path = CGMutablePath()
        path.move(to: topLeft)
        // Clockwise: top and right follow the canonical direction, bottom and
        // left run against it.
        addEdge(cut.edge(.top, of: piece), from: topLeft, to: topRight, normal: down, reversed: false, to: path)
        addEdge(cut.edge(.right, of: piece), from: topRight, to: bottomRight, normal: right, reversed: false, to: path)
        addEdge(cut.edge(.bottom, of: piece), from: bottomLeft, to: bottomRight, normal: down, reversed: true, to: path)
        addEdge(cut.edge(.left, of: piece), from: topLeft, to: bottomLeft, normal: right, reversed: true, to: path)
        path.closeSubpath()
        return path
    }

    /// Adds one edge given in canonical direction `start → end`. When
    /// `reversed`, the path is drawn from `end` back to `start`.
    private static func addEdge(_ edge: EdgeShape?, from start: CGPoint, to end: CGPoint,
                                normal: CGPoint, reversed: Bool, to path: CGMutablePath) {
        guard let edge else {
            path.addLine(to: reversed ? start : end)
            return
        }
        let along = end - start
        let length = along.length
        var points = edge.normalizedPoints.map { start + along * $0.x + normal * ($0.y * length) }
        if reversed { points.reverse() }
        for i in stride(from: 1, to: points.count, by: 3) {
            path.addCurve(to: points[i + 2], control1: points[i], control2: points[i + 1])
        }
    }
}
