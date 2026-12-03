import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// The shape of one edge shared by two neighbouring pieces.
///
/// An edge is stored once, in a canonical direction: horizontal edges run
/// left to right, vertical edges run top to bottom. `direction` says on which
/// side the knob sticks out: +1 toward increasing y (horizontal edge) or
/// increasing x (vertical edge), -1 the other way. So for the piece on the
/// "+1" side the edge is a hole, and for the other piece it is a knob.
///
/// The curve follows the classic 3-Bézier knob, with small random jitter so
/// that no two edges look alike (which is what makes big puzzles hard).
public struct EdgeShape: Codable, Hashable, Sendable {
    public var direction: Int
    /// Knob size as a fraction of the edge length (≈ 0.08…0.11).
    public var tabSize: Double
    // Jitter parameters, each a small fraction of the edge length.
    public var a: Double
    public var b: Double
    public var c: Double
    public var d: Double
    public var e: Double

    public init(direction: Int, tabSize: Double = 0.1,
                a: Double = 0, b: Double = 0, c: Double = 0, d: Double = 0, e: Double = 0) {
        self.direction = direction >= 0 ? 1 : -1
        self.tabSize = tabSize
        self.a = a
        self.b = b
        self.c = c
        self.d = d
        self.e = e
    }

    public static func random<G: RandomNumberGenerator>(using generator: inout G) -> EdgeShape {
        let jitter = 0.04
        func j() -> Double { Double.random(in: -jitter...jitter, using: &generator) }
        return EdgeShape(
            direction: Bool.random(using: &generator) ? 1 : -1,
            tabSize: Double.random(in: 0.08...0.11, using: &generator),
            a: j(), b: j(), c: j(), d: j(), e: j()
        )
    }

    /// The 10 Bézier points of the edge (start, then 3 × [control, control, end]).
    /// x runs along the edge from 0 to 1; y is perpendicular, already
    /// multiplied by `direction`, as a fraction of the edge length.
    public var normalizedPoints: [CGPoint] {
        let t = tabSize
        let raw: [(Double, Double)] = [
            (0, 0),
            (0.2, a),
            (0.5 + b + d, -t + c),
            (0.5 - t + b, t + c),
            (0.5 - 2 * t + b - d, 3 * t + c),
            (0.5 + 2 * t + b - d, 3 * t + c),
            (0.5 + t + b, t + c),
            (0.5 + b + d, -t + c),
            (0.8, e),
            (1, 0),
        ]
        let sign = Double(direction)
        return raw.map { CGPoint(x: $0.0, y: $0.1 * sign) }
    }

    /// How far, as a fraction of the edge length, the knob can reach.
    public static let maximumReach: Double = 0.38
}

public enum PieceSide: CaseIterable, Sendable {
    case top, right, bottom, left
}
