import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Board coordinates are y-down (like SwiftUI). A positive quarter turn is a
/// 90° clockwise rotation on screen.
public enum Rotation {
    /// Brings any number of quarter turns into 0...3.
    public static func normalize(_ quarterTurns: Int) -> Int {
        ((quarterTurns % 4) + 4) % 4
    }
}

public extension CGPoint {
    static func + (lhs: CGPoint, rhs: CGPoint) -> CGPoint {
        CGPoint(x: lhs.x + rhs.x, y: lhs.y + rhs.y)
    }

    static func - (lhs: CGPoint, rhs: CGPoint) -> CGPoint {
        CGPoint(x: lhs.x - rhs.x, y: lhs.y - rhs.y)
    }

    static func * (lhs: CGPoint, rhs: CGFloat) -> CGPoint {
        CGPoint(x: lhs.x * rhs, y: lhs.y * rhs)
    }

    var length: CGFloat { (x * x + y * y).squareRoot() }

    /// Rotates the point around the origin by clockwise quarter turns (y-down).
    func rotated(quarterTurns: Int) -> CGPoint {
        switch Rotation.normalize(quarterTurns) {
        case 0: return self
        case 1: return CGPoint(x: -y, y: x)
        case 2: return CGPoint(x: -x, y: -y)
        default: return CGPoint(x: y, y: -x)
        }
    }
}

/// Small, fast, deterministic generator (SplitMix64) so a puzzle can be
/// recreated from its seed and tests are reproducible.
public struct SeededGenerator: RandomNumberGenerator, Sendable {
    private var state: UInt64

    public init(seed: UInt64) {
        state = seed
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
