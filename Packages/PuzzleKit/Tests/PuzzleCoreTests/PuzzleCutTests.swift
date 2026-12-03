import XCTest
@testable import PuzzleCore

final class PuzzleCutTests: XCTestCase {
    func testGridDimensionsAreCloseToRequestedCount() {
        for count in [100, 500, 1000, 2000] {
            for ratio in [1.0, 4.0 / 3.0, 16.0 / 9.0, 3.0 / 4.0] {
                let grid = PuzzleCut.gridDimensions(approximatePieceCount: count, aspectRatio: ratio)
                let actual = grid.rows * grid.columns
                XCTAssertEqual(Double(actual), Double(count), accuracy: Double(count) * 0.1,
                               "\(count) pieces at ratio \(ratio) gave \(grid)")
                // Pieces stay roughly square.
                let pieceRatio = (ratio / Double(grid.columns)) / (1.0 / Double(grid.rows))
                XCTAssertEqual(pieceRatio, 1, accuracy: 0.25)
            }
        }
    }

    func testEdgeCountsAndBorders() {
        let cut = PuzzleCut.random(rows: 4, columns: 6, pieceSize: CGSize(width: 10, height: 10), seed: 1)
        XCTAssertEqual(cut.pieceCount, 24)
        XCTAssertEqual(cut.horizontalEdges.count, 3 * 6)
        XCTAssertEqual(cut.verticalEdges.count, 4 * 5)

        let topLeft = cut.piece(row: 0, column: 0)!
        XCTAssertNil(cut.edge(.top, of: topLeft))
        XCTAssertNil(cut.edge(.left, of: topLeft))
        XCTAssertNotNil(cut.edge(.right, of: topLeft))
        XCTAssertNotNil(cut.edge(.bottom, of: topLeft))

        let bottomRight = cut.piece(row: 3, column: 5)!
        XCTAssertNil(cut.edge(.bottom, of: bottomRight))
        XCTAssertNil(cut.edge(.right, of: bottomRight))
    }

    func testNeighboursShareTheSameEdge() {
        let cut = PuzzleCut.random(rows: 5, columns: 7, pieceSize: CGSize(width: 10, height: 12), seed: 42)
        for piece in 0..<cut.pieceCount {
            if let right = cut.piece(row: cut.row(of: piece), column: cut.column(of: piece) + 1) {
                XCTAssertEqual(cut.edge(.right, of: piece), cut.edge(.left, of: right))
            }
            if let below = cut.piece(row: cut.row(of: piece) + 1, column: cut.column(of: piece)) {
                XCTAssertEqual(cut.edge(.bottom, of: piece), cut.edge(.top, of: below))
            }
        }
    }

    func testNeighbours() {
        let cut = PuzzleCut.random(rows: 3, columns: 3, pieceSize: CGSize(width: 1, height: 1), seed: 0)
        XCTAssertEqual(Set(cut.neighbours(of: 0)), [1, 3])
        XCTAssertEqual(Set(cut.neighbours(of: 4)), [1, 3, 5, 7])
        XCTAssertEqual(Set(cut.neighbours(of: 8)), [5, 7])
    }

    func testSameSeedGivesSameCut() {
        let size = CGSize(width: 10, height: 10)
        XCTAssertEqual(PuzzleCut.random(rows: 10, columns: 10, pieceSize: size, seed: 7),
                       PuzzleCut.random(rows: 10, columns: 10, pieceSize: size, seed: 7))
        XCTAssertNotEqual(PuzzleCut.random(rows: 10, columns: 10, pieceSize: size, seed: 7),
                          PuzzleCut.random(rows: 10, columns: 10, pieceSize: size, seed: 8))
    }

    func testKnobsStayInsideTheMargin() {
        var generator = SeededGenerator(seed: 3)
        for _ in 0..<1000 {
            let edge = EdgeShape.random(using: &generator)
            let points = edge.normalizedPoints
            XCTAssertEqual(points.count, 10)
            XCTAssertEqual(points.first, CGPoint(x: 0, y: 0))
            XCTAssertEqual(points.last, CGPoint(x: 1, y: 0))
            for point in points {
                XCTAssertLessThanOrEqual(abs(point.y), EdgeShape.maximumReach)
            }
        }
    }
}
