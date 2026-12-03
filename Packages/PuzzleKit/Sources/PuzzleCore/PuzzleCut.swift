import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// How an image is cut into pieces: a grid of `rows × columns` pieces of
/// `pieceSize` (in image pixels), and the shape of every inner edge.
///
/// Piece ids are `row * columns + column`. The piece's "home" is where it sits
/// in the finished puzzle, in image coordinates.
public struct PuzzleCut: Codable, Hashable, Sendable {
    public let rows: Int
    public let columns: Int
    public let pieceSize: CGSize
    /// Edges between row r-1 and row r, at index (r-1) * columns + c.
    public let horizontalEdges: [EdgeShape]
    /// Edges between column c-1 and column c, at index r * (columns-1) + (c-1).
    public let verticalEdges: [EdgeShape]

    public init(rows: Int, columns: Int, pieceSize: CGSize,
                horizontalEdges: [EdgeShape], verticalEdges: [EdgeShape]) {
        precondition(rows >= 1 && columns >= 1, "A puzzle needs at least one piece")
        precondition(horizontalEdges.count == (rows - 1) * columns, "Wrong number of horizontal edges")
        precondition(verticalEdges.count == rows * (columns - 1), "Wrong number of vertical edges")
        self.rows = rows
        self.columns = columns
        self.pieceSize = pieceSize
        self.horizontalEdges = horizontalEdges
        self.verticalEdges = verticalEdges
    }

    /// A classic grid cut with randomly shaped knobs.
    public static func random(rows: Int, columns: Int, pieceSize: CGSize, seed: UInt64) -> PuzzleCut {
        var generator = SeededGenerator(seed: seed)
        let horizontal = (0..<((rows - 1) * columns)).map { _ in EdgeShape.random(using: &generator) }
        let vertical = (0..<(rows * (columns - 1))).map { _ in EdgeShape.random(using: &generator) }
        return PuzzleCut(rows: rows, columns: columns, pieceSize: pieceSize,
                         horizontalEdges: horizontal, verticalEdges: vertical)
    }

    /// Picks a grid close to `approximatePieceCount` with nearly square pieces
    /// for an image of the given width / height ratio.
    public static func gridDimensions(approximatePieceCount count: Int,
                                      aspectRatio: Double) -> (rows: Int, columns: Int) {
        let n = Double(max(count, 4))
        let ratio = aspectRatio > 0 ? aspectRatio : 1
        let columns = max(2, Int((n * ratio).squareRoot().rounded()))
        let rows = max(2, Int((n / Double(columns)).rounded()))
        return (rows, columns)
    }

    public var pieceCount: Int { rows * columns }

    public var imageSize: CGSize {
        CGSize(width: pieceSize.width * CGFloat(columns), height: pieceSize.height * CGFloat(rows))
    }

    public func row(of piece: Int) -> Int { piece / columns }
    public func column(of piece: Int) -> Int { piece % columns }

    public func piece(row: Int, column: Int) -> Int? {
        guard (0..<rows).contains(row), (0..<columns).contains(column) else { return nil }
        return row * columns + column
    }

    /// Where the piece's body sits in the finished image.
    public func homeRect(of piece: Int) -> CGRect {
        CGRect(x: CGFloat(column(of: piece)) * pieceSize.width,
               y: CGFloat(row(of: piece)) * pieceSize.height,
               width: pieceSize.width, height: pieceSize.height)
    }

    public func homeCenter(of piece: Int) -> CGPoint {
        let rect = homeRect(of: piece)
        return CGPoint(x: rect.midX, y: rect.midY)
    }

    /// The pieces that share an edge with `piece` (2 to 4 of them).
    public func neighbours(of piece: Int) -> [Int] {
        let r = row(of: piece), c = column(of: piece)
        return [self.piece(row: r - 1, column: c),
                self.piece(row: r, column: c + 1),
                self.piece(row: r + 1, column: c),
                self.piece(row: r, column: c - 1)].compactMap { $0 }
    }

    /// The edge on one side of a piece, in canonical direction. `nil` is a
    /// flat border edge.
    public func edge(_ side: PieceSide, of piece: Int) -> EdgeShape? {
        let r = row(of: piece), c = column(of: piece)
        switch side {
        case .top:
            return r > 0 ? horizontalEdges[(r - 1) * columns + c] : nil
        case .bottom:
            return r < rows - 1 ? horizontalEdges[r * columns + c] : nil
        case .left:
            return c > 0 ? verticalEdges[r * (columns - 1) + (c - 1)] : nil
        case .right:
            return c < columns - 1 ? verticalEdges[r * (columns - 1) + c] : nil
        }
    }

    /// Extra room around a piece body that its knobs can reach into.
    public var knobMargin: CGFloat {
        CGFloat(EdgeShape.maximumReach) * max(pieceSize.width, pieceSize.height)
    }
}
