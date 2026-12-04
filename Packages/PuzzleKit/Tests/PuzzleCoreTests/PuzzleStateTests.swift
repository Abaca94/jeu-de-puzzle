import XCTest
@testable import PuzzleCore

final class PuzzleStateTests: XCTestCase {
    private let pieceSize = CGSize(width: 100, height: 80)

    private func makeState(rows: Int = 3, columns: Int = 4, rotation: Bool = false, seed: UInt64 = 1) -> PuzzleState {
        let cut = PuzzleCut.random(rows: rows, columns: columns, pieceSize: pieceSize, seed: seed)
        return PuzzleState(cut: cut, allowsRotation: rotation,
                           scatterIn: PuzzleState.defaultTable(for: cut), seed: seed)
    }

    /// Puts a group exactly where it would be in the finished image, then shifts it.
    private func place(_ state: inout PuzzleState, piece: Int, at offset: CGPoint) {
        let id = state.groupID(ofPiece: piece)
        let group = state.groups[id]!
        state.moveGroup(id, by: offset - group.offset)
    }

    func testStartsWithEveryPieceLooseInsideTheTable() {
        let state = makeState()
        let table = PuzzleState.defaultTable(for: state.cut)
        XCTAssertEqual(state.groupCount, 12)
        XCTAssertEqual(state.zOrder.count, 12)
        XCTAssertFalse(state.isComplete)
        XCTAssertEqual(state.progress, 0)
        for piece in 0..<12 {
            XCTAssertTrue(table.contains(state.boardCenter(ofPiece: piece)))
            XCTAssertEqual(state.group(containing: piece).rotation, 0)
        }
    }

    func testScatterIsDeterministic() {
        XCTAssertEqual(makeState(seed: 5), makeState(seed: 5))
    }

    func testHitTestingFindsTopmostGroup() {
        var state = makeState()
        place(&state, piece: 0, at: .zero)
        place(&state, piece: 5, at: CGPoint(x: 1000, y: 1000))
        state.bringToFront(state.groupID(ofPiece: 0))
        // Piece 0 body is (0,0)-(100,80) on the board.
        XCTAssertEqual(state.groupID(at: CGPoint(x: 50, y: 40)), state.groupID(ofPiece: 0))
        // Move piece 1's group over it and bring it to front.
        let other = state.groupID(ofPiece: 1)
        place(&state, piece: 1, at: CGPoint(x: -100, y: 0)) // piece 1 home x is 100, so it lands on 0...100
        state.bringToFront(other)
        XCTAssertEqual(state.groupID(at: CGPoint(x: 50, y: 40)), other)
        XCTAssertNil(state.groupID(at: CGPoint(x: -5000, y: -5000)))
    }

    func testNeighboursSnapWhenCloseEnough() {
        var state = makeState()
        place(&state, piece: 0, at: CGPoint(x: 500, y: 500))
        place(&state, piece: 1, at: CGPoint(x: 508, y: 495))
        let dropped = state.groupID(ofPiece: 1)
        XCTAssertEqual(state.snapGroup(dropped, tolerance: 20), 1)
        XCTAssertEqual(state.groupID(ofPiece: 0), state.groupID(ofPiece: 1))
        XCTAssertEqual(state.groupCount, 11)
        // The dropped piece slid exactly into place next to piece 0.
        let group = state.group(containing: 1)
        XCTAssertEqual(group.offset, CGPoint(x: 500, y: 500))
        XCTAssertEqual(state.boardCenter(ofPiece: 1).x - state.boardCenter(ofPiece: 0).x, 100)
    }

    func testFarOrNonNeighbourPiecesDoNotSnap() {
        var state = makeState()
        place(&state, piece: 0, at: CGPoint(x: 500, y: 500))
        place(&state, piece: 1, at: CGPoint(x: 560, y: 500))
        XCTAssertEqual(state.snapGroup(state.groupID(ofPiece: 1), tolerance: 20), 0)
        // Piece 2 is not a neighbour of piece 0, even when perfectly aligned.
        place(&state, piece: 2, at: CGPoint(x: 500, y: 500))
        XCTAssertEqual(state.snapGroup(state.groupID(ofPiece: 2), tolerance: 20), 0)
        XCTAssertEqual(state.groupCount, 12)
    }

    func testDropCanJoinSeveralGroupsAtOnce() {
        var state = makeState()
        let origin = CGPoint(x: 300, y: 300)
        place(&state, piece: 0, at: origin)
        place(&state, piece: 2, at: origin)
        place(&state, piece: 1, at: origin + CGPoint(x: 4, y: -3))
        XCTAssertEqual(state.snapGroup(state.groupID(ofPiece: 1), tolerance: 20), 2)
        XCTAssertEqual(Set(state.group(containing: 1).pieces), [0, 1, 2])
    }

    func testRotationMustMatchToSnap() {
        var state = makeState(rotation: true, seed: 9)
        // Bring pieces 0 and 1 to rotation 0.
        for piece in [0, 1] {
            let id = state.groupID(ofPiece: piece)
            while state.groups[id]!.rotation != 0 { state.rotateGroup(id) }
        }
        place(&state, piece: 0, at: .zero)
        place(&state, piece: 1, at: .zero)
        let id1 = state.groupID(ofPiece: 1)
        state.rotateGroup(id1)
        place(&state, piece: 1, at: .zero)
        XCTAssertEqual(state.snapGroup(id1, tolerance: 20), 0)
        state.rotateGroup(id1, clockwise: false)
        place(&state, piece: 1, at: .zero)
        XCTAssertEqual(state.snapGroup(id1, tolerance: 20), 1)
    }

    func testRotationTurnsAroundTheGroupCentre() {
        var state = makeState(rotation: true)
        let id = state.groupID(ofPiece: 6)
        let before = state.boardCenter(ofPiece: 6)
        let rotation = state.groups[id]!.rotation
        state.rotateGroup(id)
        XCTAssertEqual(state.groups[id]!.rotation, Rotation.normalize(rotation + 1))
        let after = state.boardCenter(ofPiece: 6)
        XCTAssertEqual(after.x, before.x, accuracy: 1e-9)
        XCTAssertEqual(after.y, before.y, accuracy: 1e-9)
        for _ in 0..<3 { state.rotateGroup(id) }
        XCTAssertEqual(state.groups[id]!.rotation, rotation)
    }

    func testRotationIsIgnoredWhenTurnedOff() {
        var state = makeState(rotation: false)
        let id = state.groupID(ofPiece: 0)
        state.rotateGroup(id)
        XCTAssertEqual(state.groups[id]!.rotation, 0)
    }

    func testSolvingEverythingCompletesThePuzzle() {
        var state = makeState(rows: 4, columns: 5)
        for piece in 0..<state.cut.pieceCount {
            place(&state, piece: piece, at: CGPoint(x: 2, y: 2))
        }
        // Dropping one piece pulls in its neighbours, and so on outward.
        for piece in 0..<state.cut.pieceCount {
            state.snapGroup(state.groupID(ofPiece: piece), tolerance: 10)
        }
        XCTAssertTrue(state.isComplete)
        XCTAssertEqual(state.progress, 1)
        XCTAssertEqual(state.zOrder.count, 1)
    }

    func testStateSurvivesEncoding() throws {
        var state = makeState(rotation: true)
        place(&state, piece: 0, at: .zero)
        place(&state, piece: 1, at: .zero)
        state.snapGroup(state.groupID(ofPiece: 1), tolerance: 5)
        let data = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(PuzzleState.self, from: data)
        XCTAssertEqual(decoded, state)
    }
}

final class ScatterAroundTests: XCTestCase {
    private func makeState(rows: Int, columns: Int, seed: UInt64) -> PuzzleState {
        let cut = PuzzleCut.random(rows: rows, columns: columns, pieceSize: CGSize(width: 100, height: 80), seed: seed)
        return PuzzleState(cut: cut, allowsRotation: true, scatterIn: PuzzleState.defaultTable(for: cut),
                           keepingFree: PuzzleState.assemblyArea(for: cut), seed: seed)
    }

    func testMiddleStaysFreeAndPiecesStayOnTheTable() {
        for (rows, columns) in [(4, 6), (10, 15), (30, 40)] {
            let state = makeState(rows: rows, columns: columns, seed: UInt64(rows))
            let free = PuzzleState.assemblyArea(for: state.cut)
            let table = PuzzleState.defaultTable(for: state.cut)
            for piece in 0..<state.cut.pieceCount {
                let center = state.boardCenter(ofPiece: piece)
                XCTAssertFalse(free.contains(center), "piece \(piece) in the middle")
                XCTAssertTrue(table.contains(center), "piece \(piece) off the table")
            }
        }
    }

    func testTableLeavesAsMuchRoomAroundAsThePicture() {
        let state = makeState(rows: 20, columns: 30, seed: 1)
        let image = state.cut.imageSize
        let table = PuzzleState.defaultTable(for: state.cut)
        let free = PuzzleState.assemblyArea(for: state.cut)
        let band = table.width * table.height - free.width * free.height
        XCTAssertEqual(band, 1.6 * image.width * image.height, accuracy: 1)
        XCTAssertTrue(table.contains(free))
    }

    func testPiecesSpreadOnAllSides() {
        let state = makeState(rows: 10, columns: 15, seed: 3)
        let free = PuzzleState.assemblyArea(for: state.cut)
        let centers = (0..<state.cut.pieceCount).map { state.boardCenter(ofPiece: $0) }
        XCTAssertTrue(centers.contains { $0.x < free.minX })
        XCTAssertTrue(centers.contains { $0.x > free.maxX })
        XCTAssertTrue(centers.contains { $0.y < free.minY })
        XCTAssertTrue(centers.contains { $0.y > free.maxY })
    }

    func testSameSeedSameScatter() {
        XCTAssertEqual(makeState(rows: 5, columns: 5, seed: 8), makeState(rows: 5, columns: 5, seed: 8))
    }
}
