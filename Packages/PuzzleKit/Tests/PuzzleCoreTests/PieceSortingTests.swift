import XCTest
@testable import PuzzleCore

final class PieceSortingTests: XCTestCase {
    private let pieceSize = CGSize(width: 100, height: 80)

    private func makeState(rows: Int = 5, columns: Int = 6, rotation: Bool = true, seed: UInt64 = 3) -> PuzzleState {
        let cut = PuzzleCut.random(rows: rows, columns: columns, pieceSize: pieceSize, seed: seed)
        return PuzzleState(cut: cut, allowsRotation: rotation,
                           scatterIn: PuzzleState.defaultTable(for: cut), seed: seed)
    }

    /// Centres of the pieces in each tray, read back from the board.
    private func pieces(in tray: PieceTray, of state: PuzzleState) -> [Int] {
        (0..<state.cut.pieceCount).filter { tray.frame.contains(state.boardCenter(ofPiece: $0)) }
    }

    private func assertNoOverlap(_ state: PuzzleState, pieces: [Int], file: StaticString = #filePath, line: UInt = #line) {
        let cell = TableLayout.cellSize(for: state.cut)
        let centers = pieces.map { state.boardCenter(ofPiece: $0) }
        for i in centers.indices {
            for j in centers.indices where j > i {
                XCTAssertGreaterThanOrEqual((centers[i] - centers[j]).length, cell - 0.001,
                                            "pieces \(pieces[i]) and \(pieces[j]) overlap", file: file, line: line)
            }
        }
    }

    // MARK: Edges

    func testEdgeAndCornerPieces() {
        let cut = makeState().cut
        let edges = (0..<cut.pieceCount).filter { cut.isEdgePiece($0) }
        let corners = (0..<cut.pieceCount).filter { cut.isCornerPiece($0) }
        XCTAssertEqual(edges.count, 2 * 5 + 2 * 6 - 4)
        XCTAssertEqual(Set(corners), [0, 5, 24, 29])
        XCTAssertFalse(cut.isEdgePiece(7))
    }

    func testFilterOnlyAffectsLoosePieces() {
        let state = makeState()
        let cut = state.cut
        let edge = state.group(containing: 1), inner = state.group(containing: 7)
        XCTAssertTrue(PieceFilter.edges.includes(edge, in: cut))
        XCTAssertFalse(PieceFilter.edges.includes(inner, in: cut))
        XCTAssertTrue(PieceFilter.inner.includes(inner, in: cut))
        XCTAssertFalse(PieceFilter.inner.includes(edge, in: cut))
        XCTAssertTrue(PieceFilter.all.includes(edge, in: cut))
        let big = PieceGroup(id: 99, pieces: [1, 7], offset: .zero, rotation: 0)
        XCTAssertTrue(PieceFilter.edges.includes(big, in: cut))
        XCTAssertTrue(PieceFilter.inner.includes(big, in: cut))
    }

    // MARK: Colours

    func testColorFamilies() {
        XCTAssertEqual(ColorFamily(hue: 0.0, saturation: 0.9, brightness: 0.9), .red)
        XCTAssertEqual(ColorFamily(hue: 0.99, saturation: 0.9, brightness: 0.9), .red)
        XCTAssertEqual(ColorFamily(hue: 1 / 3, saturation: 0.9, brightness: 0.9), .green)
        XCTAssertEqual(ColorFamily(hue: 2 / 3, saturation: 0.9, brightness: 0.9), .blue)
        XCTAssertEqual(ColorFamily(hue: 0.15, saturation: 0.9, brightness: 0.9), .yellow)
        XCTAssertEqual(ColorFamily(hue: 0.5, saturation: 0.05, brightness: 0.95), .white)
        XCTAssertEqual(ColorFamily(hue: 0.5, saturation: 0.05, brightness: 0.5), .gray)
        XCTAssertEqual(ColorFamily(hue: 0.5, saturation: 0.9, brightness: 0.1), .black)
    }

    func testHSV() {
        let (h, s, v) = PieceColor.hsv(red: 0, green: 0, blue: 1)
        XCTAssertEqual(h, 2 / 3, accuracy: 0.0001)
        XCTAssertEqual(s, 1)
        XCTAssertEqual(v, 1)
        XCTAssertEqual(PieceColor.hsv(red: 1, green: 0, blue: 0.2).0, 1 - 0.2 / 6, accuracy: 0.0001)
    }

    private func bitmap(_ pixels: [(UInt8, UInt8, UInt8, Int)]) -> [UInt8] {
        pixels.flatMap { pixel in Array(repeating: [pixel.0, pixel.1, pixel.2, 255], count: pixel.3).flatMap { $0 } }
    }

    func testDominantColorIsTheMostCommonFamily() {
        let mostlyBlue = bitmap([(20, 40, 220, 90), (230, 30, 30, 40), (240, 240, 240, 14)])
        XCTAssertEqual(PieceColor.dominant(rgba: mostlyBlue).family, .blue)
        let dark = bitmap([(10, 10, 12, 100), (250, 200, 0, 44)])
        XCTAssertEqual(PieceColor.dominant(rgba: dark).family, .black)
    }

    func testDominantRedAveragesAcrossHueZero() {
        // Reds on both sides of hue 0 must not average to cyan.
        let reds = bitmap([(230, 20, 40, 50), (230, 40, 20, 50)])
        let color = PieceColor.dominant(rgba: reds)
        XCTAssertEqual(color.family, .red)
        XCTAssertTrue(color.hue < 0.05 || color.hue > 0.95)
    }

    func testDominantIgnoresTransparentPixels() {
        let bytes = [UInt8](repeating: 0, count: 4 * 50) + bitmap([(30, 200, 40, 5)])
        XCTAssertEqual(PieceColor.dominant(rgba: bytes).family, .green)
    }

    // MARK: Trays

    func testSeparatingEdgesPutsEveryLoosePieceInItsTray() {
        var state = makeState()
        state.arrangeLoosePieces(.edgesApart, colors: [])
        let cut = state.cut
        XCTAssertEqual(state.trays.map(\.title), ["Coins et bords", "Intérieur"])
        XCTAssertEqual(state.trays.map(\.pieceCount), [18, 12])

        let edgeTray = pieces(in: state.trays[0], of: state)
        let innerTray = pieces(in: state.trays[1], of: state)
        XCTAssertEqual(Set(edgeTray), Set((0..<30).filter { cut.isEdgePiece($0) }))
        XCTAssertEqual(Set(innerTray), Set((0..<30).filter { !cut.isEdgePiece($0) }))
        assertNoOverlap(state, pieces: Array(0..<30))

        // Trays sit under the scatter table and don't overlap.
        let table = PuzzleState.defaultTable(for: cut)
        for tray in state.trays { XCTAssertGreaterThan(tray.frame.minY, table.maxY) }
        XCTAssertFalse(state.trays[0].frame.intersects(state.trays[1].frame))
        // Sorting moves pieces but never turns or joins them.
        XCTAssertEqual(state.groupCount, 30)
    }

    func testCornersComeFirstInTheEdgeTray() {
        var state = makeState()
        state.arrangeLoosePieces(.edgesApart, colors: [])
        let tray = state.trays[0]
        // Reading order inside the tray: row by row, left to right.
        let ordered = pieces(in: tray, of: state).sorted {
            let a = state.boardCenter(ofPiece: $0), b = state.boardCenter(ofPiece: $1)
            return abs(a.y - b.y) > 1 ? a.y < b.y : a.x < b.x
        }
        XCTAssertEqual(Set(ordered.prefix(4)), [0, 5, 24, 29])
    }

    func testSpreadDoesNotGiveAwayTheSolutionOrder() {
        var state = makeState(rows: 8, columns: 10, seed: 11)
        state.arrangeLoosePieces(.spread, colors: [])
        XCTAssertEqual(state.trays.count, 1)
        let ordered = (0..<80).sorted {
            let a = state.boardCenter(ofPiece: $0), b = state.boardCenter(ofPiece: $1)
            return abs(a.y - b.y) > 1 ? a.y < b.y : a.x < b.x
        }
        XCTAssertNotEqual(ordered, Array(0..<80))
        assertNoOverlap(state, pieces: Array(0..<80))
    }

    func testSortingByColorMakesOneTrayPerColor() {
        var state = makeState()
        let palette: [PieceColor] = [
            PieceColor(hue: 0, saturation: 0.9, brightness: 0.9),       // red
            PieceColor(hue: 2 / 3, saturation: 0.9, brightness: 0.9),   // blue
            PieceColor(hue: 0, saturation: 0, brightness: 0.95),        // white
        ]
        let colors = (0..<30).map { palette[$0 % 3] }
        state.arrangeLoosePieces(.byColor, colors: colors)
        XCTAssertEqual(state.trays.map(\.title), ["Coins et bords", "Rouges", "Bleus", "Clairs"])
        for tray in state.trays.dropFirst() {
            let inTray = pieces(in: tray, of: state)
            XCTAssertEqual(inTray.count, tray.pieceCount)
            XCTAssertEqual(Set(inTray.map { colors[$0].family.name }), [tray.title])
            XCTAssertTrue(inTray.allSatisfy { !state.cut.isEdgePiece($0) })
        }
        assertNoOverlap(state, pieces: Array(0..<30))
    }

    func testJoinedPiecesStayPut() {
        var state = makeState(rotation: false)
        // Put pieces 7 and 8 where they belong so they join.
        for piece in [7, 8] {
            let id = state.groupID(ofPiece: piece)
            state.moveGroup(id, by: CGPoint(x: 5000, y: 0) - state.groups[id]!.offset)
        }
        XCTAssertEqual(state.snapGroup(state.groupID(ofPiece: 7), tolerance: 1), 1)
        let joined = state.group(containing: 7)

        state.arrangeLoosePieces(.edgesApart, colors: [])
        XCTAssertEqual(state.group(containing: 7), joined)
        XCTAssertEqual(state.trays.map(\.pieceCount), [18, 10])
        XCTAssertFalse(state.loosePieces.contains(7))
    }

    func testManyPiecesWrapIntoRowsOfTrays() {
        var state = makeState(rows: 30, columns: 40, seed: 2)
        let colors = (0..<1200).map { PieceColor(hue: Double($0 % 8) / 8, saturation: 0.8, brightness: 0.8) }
        state.arrangeLoosePieces(.byColor, colors: colors)
        let table = PuzzleState.defaultTable(for: state.cut)
        let cell = TableLayout.cellSize(for: state.cut)
        for tray in state.trays {
            XCTAssertGreaterThanOrEqual(tray.frame.minX, table.minX - 0.001)
            XCTAssertLessThanOrEqual(tray.frame.maxX, table.minX + max(table.width, cell * 6 + cell * 0.6) + 0.001)
        }
        for i in state.trays.indices {
            for j in state.trays.indices where j > i {
                XCTAssertFalse(state.trays[i].frame.intersects(state.trays[j].frame))
            }
        }
        XCTAssertEqual(state.trays.map(\.pieceCount).reduce(0, +), 1200)
        XCTAssertTrue(state.contentBounds.contains(state.trays.last!.frame))
    }

    func testTraysSurviveSaving() throws {
        var state = makeState()
        state.arrangeLoosePieces(.edgesApart, colors: [])
        let decoded = try JSONDecoder().decode(PuzzleState.self, from: JSONEncoder().encode(state))
        XCTAssertEqual(decoded, state)
        state.removeTrays()
        XCTAssertTrue(state.trays.isEmpty)
    }

    // MARK: Selection

    func testPlacingAGroupKeepsItsRotation() {
        var state = makeState()
        let id = state.groupID(ofPiece: 7)
        let rotation = state.groups[id]!.rotation
        state.placeGroup(id, centeredAt: CGPoint(x: 123, y: -45))
        XCTAssertEqual(state.boardCenter(ofPiece: 7).x, 123, accuracy: 0.001)
        XCTAssertEqual(state.boardCenter(ofPiece: 7).y, -45, accuracy: 0.001)
        XCTAssertEqual(state.groups[id]!.rotation, rotation)
    }

    func testSelectingByRectangle() {
        var state = makeState()
        for piece in 0..<30 { state.placeGroup(state.groupID(ofPiece: piece), centeredAt: CGPoint(x: -9000, y: 0)) }
        state.placeGroup(state.groupID(ofPiece: 3), centeredAt: CGPoint(x: 10, y: 10))
        state.placeGroup(state.groupID(ofPiece: 9), centeredAt: CGPoint(x: 90, y: 50))
        let found = state.groupIDs(in: CGRect(x: 0, y: 0, width: 100, height: 100))
        XCTAssertEqual(Set(found), [state.groupID(ofPiece: 3), state.groupID(ofPiece: 9)])
    }

    func testAligningASelection() {
        var state = makeState()
        let ids = [2, 7, 13, 21, 28].map { state.groupID(ofPiece: $0) }
        let centers = ids.map { state.boardCenter(ofGroup: $0)! }
        state.arrangeGroups(ids)
        assertNoOverlap(state, pieces: [2, 7, 13, 21, 28])
        // The row starts where the selection was.
        let cell = TableLayout.cellSize(for: state.cut)
        let first = state.boardCenter(ofGroup: ids[0])!
        XCTAssertEqual(first.x, centers.map(\.x).min()!, accuracy: 0.001)
        XCTAssertEqual(first.y, centers.map(\.y).min()!, accuracy: 0.001)
        let second = state.boardCenter(ofGroup: ids[1])!
        XCTAssertEqual(second.x - first.x, cell, accuracy: 0.001)
    }

    func testBringingSeveralGroupsToFrontKeepsTheirOrder() {
        var state = makeState()
        let picked = Set(state.zOrder.prefix(3))
        let before = state.zOrder.filter { picked.contains($0) }
        state.bringToFront(picked)
        XCTAssertEqual(Array(state.zOrder.suffix(3)), before)
        XCTAssertEqual(state.zOrder.count, 30)
    }
}

final class ManualTrayTests: XCTestCase {
    private func makeState() -> PuzzleState {
        let cut = PuzzleCut.random(rows: 5, columns: 6, pieceSize: CGSize(width: 100, height: 80), seed: 4)
        var state = PuzzleState(cut: cut, allowsRotation: true, scatterIn: PuzzleState.defaultTable(for: cut), seed: 4)
        // Clear the area used by the tests.
        for piece in 0..<cut.pieceCount {
            state.placeGroup(state.groupID(ofPiece: piece), centeredAt: CGPoint(x: -20_000, y: Double(piece) * 400))
        }
        return state
    }

    private func pieces(in tray: PieceTray, of state: PuzzleState) -> [Int] {
        (0..<state.cut.pieceCount).filter { tray.frame.contains(state.boardCenter(ofPiece: $0)) }
    }

    private func assertNoOverlap(_ state: PuzzleState, pieces: [Int], file: StaticString = #filePath, line: UInt = #line) {
        let cell = TableLayout.cellSize(for: state.cut)
        let centers = pieces.map { state.boardCenter(ofPiece: $0) }
        for i in centers.indices {
            for j in centers.indices where j > i {
                XCTAssertGreaterThanOrEqual((centers[i] - centers[j]).length, cell - 0.001, file: file, line: line)
            }
        }
    }

    func testNewTrayIsEmptyAndCentred() {
        var state = makeState()
        let id = state.addTray(title: "Ciel", centeredAt: CGPoint(x: 1000, y: 1000))
        let tray = state.trays.first { $0.id == id }!
        XCTAssertTrue(tray.isManual)
        XCTAssertEqual(tray.frame.midX, 1000, accuracy: 0.001)
        XCTAssertEqual(tray.frame.midY, 1000, accuracy: 0.001)
        XCTAssertEqual(state.pieceCount(in: tray), 0)
        XCTAssertEqual(TableLayout.slots(of: tray, cell: TableLayout.cellSize(for: state.cut)).count, 18)
    }

    func testDroppedPiecesFillTheFirstPlacesInOrder() {
        var state = makeState()
        let trayID = state.addTray(title: "Bac", centeredAt: CGPoint(x: 1000, y: 1000))
        let cell = TableLayout.cellSize(for: state.cut)
        let slots = TableLayout.slots(of: state.trays[0], cell: cell)

        // Dropped anywhere in an empty tray: it takes the first place.
        let first = state.groupID(ofPiece: 7)
        state.placeGroup(first, centeredAt: slots[4] + CGPoint(x: 20, y: -15))
        XCTAssertTrue(state.dropIntoTray(first))
        XCTAssertEqual((state.boardCenter(ofGroup: first)! - slots[0]).length, 0, accuracy: 0.001)
        // The tray fits its single row.
        XCTAssertEqual(state.trays[0].size.height,
                       TableLayout.traySize(columns: 6, rows: 1, cell: cell).height, accuracy: 0.001)

        // Dropped on the left of it: it slides in first, the other moves along.
        let second = state.groupID(ofPiece: 8)
        state.placeGroup(second, centeredAt: slots[0] - CGPoint(x: cell * 0.3, y: 0))
        XCTAssertTrue(state.dropIntoTray(second))
        XCTAssertEqual((state.boardCenter(ofGroup: second)! - slots[0]).length, 0, accuracy: 0.001)
        XCTAssertEqual((state.boardCenter(ofGroup: first)! - slots[1]).length, 0, accuracy: 0.001)
        XCTAssertEqual(state.pieceCount(in: state.trays[0]), 2)
        XCTAssertEqual(state.looseGroupIDs(inTray: trayID).count, 2)
    }

    func testTrayShrinksWhenPiecesLeave() {
        var state = makeState()
        state.addTray(title: "Petit", centeredAt: CGPoint(x: 1000, y: 1000), columns: 2, rows: 1)
        let cell = TableLayout.cellSize(for: state.cut)
        let ids = [1, 2, 3, 4, 5].map { state.groupID(ofPiece: $0) }
        for id in ids {
            state.placeGroup(id, centeredAt: CGPoint(x: state.trays[0].frame.midX, y: state.trays[0].frame.maxY - 5))
            XCTAssertTrue(state.dropIntoTray(id))
        }
        XCTAssertEqual(state.trays[0].size.height,
                       TableLayout.traySize(columns: 2, rows: 3, cell: cell).height, accuracy: 0.001)

        // Take out three pieces: the two left close up into one row.
        let trayIDs = state.trayIDs(holding: Array(ids.prefix(3)))
        XCTAssertEqual(trayIDs, [state.trays[0].id])
        for id in ids.prefix(3) { state.placeGroup(id, centeredAt: CGPoint(x: 5000, y: 5000 + CGFloat(id) * cell)) }
        state.compactTrays(trayIDs)
        let tray = state.trays[0]
        XCTAssertEqual(tray.size.height, TableLayout.traySize(columns: 2, rows: 1, cell: cell).height, accuracy: 0.001)
        let slots = TableLayout.slots(of: tray, cell: cell)
        let left = ids.suffix(2).map { state.boardCenter(ofGroup: $0)! }
        XCTAssertTrue(left.allSatisfy { center in slots.contains { ($0 - center).length < 0.001 } })
        XCTAssertEqual(state.pieceCount(in: tray), 2)

        // Emptied by hand: a made-by-hand tray stays, one row tall.
        for id in ids.suffix(2) { state.placeGroup(id, centeredAt: CGPoint(x: 8000, y: 8000 + CGFloat(id) * cell)) }
        state.compactTrays([tray.id])
        XCTAssertEqual(state.trays.count, 1)
        XCTAssertEqual(state.trays[0].size.height, TableLayout.traySize(columns: 2, rows: 1, cell: cell).height, accuracy: 0.001)
    }

    func testAutomaticTrayGoesAwayWhenEmptied() {
        var state = makeState()
        state.arrangeLoosePieces(.edgesApart, colors: [])
        guard let inner = state.trays.first(where: { $0.title == "Intérieur" }) else { return XCTFail("no inner tray") }
        let heightBefore = inner.size.height
        let innerPieces = pieces(in: inner, of: state)
        XCTAssertGreaterThan(innerPieces.count, 4)

        // Compacting a full tray changes nothing.
        let centers = innerPieces.map { state.boardCenter(ofPiece: $0) }
        state.compactTrays([inner.id])
        for (piece, center) in zip(innerPieces, centers) {
            XCTAssertEqual((state.boardCenter(ofPiece: piece) - center).length, 0, accuracy: 0.001)
        }
        XCTAssertEqual(state.trays.first { $0.id == inner.id }!.size.height, heightBefore, accuracy: 0.001)

        // Half of them leave: the tray gets shorter and has no gap.
        let leaving = Array(innerPieces.prefix(innerPieces.count / 2 + 1))
        for (n, piece) in leaving.enumerated() {
            state.placeGroup(state.groupID(ofPiece: piece), centeredAt: CGPoint(x: -9000, y: CGFloat(n) * 500))
        }
        state.compactTrays([inner.id])
        let shrunk = state.trays.first { $0.id == inner.id }!
        XCTAssertLessThan(shrunk.size.height, heightBefore)
        let staying = innerPieces.filter { !leaving.contains($0) }
        XCTAssertEqual(Set(pieces(in: shrunk, of: state)), Set(staying))
        assertNoOverlap(state, pieces: staying)

        for (n, piece) in staying.enumerated() {
            state.placeGroup(state.groupID(ofPiece: piece), centeredAt: CGPoint(x: -12000, y: CGFloat(n) * 500))
        }
        state.compactTrays([inner.id])
        XCTAssertFalse(state.trays.contains { $0.id == inner.id })
    }

    func testPieceOutsideTraysIsLeftAlone() {
        var state = makeState()
        state.addTray(title: "Bac", centeredAt: CGPoint(x: 1000, y: 1000))
        let id = state.groupID(ofPiece: 3)
        state.placeGroup(id, centeredAt: CGPoint(x: 5000, y: 5000))
        XCTAssertFalse(state.dropIntoTray(id))
        XCTAssertEqual(state.boardCenter(ofGroup: id)!.x, 5000, accuracy: 0.001)
    }

    func testFullTrayGrowsByOneRow() {
        var state = makeState()
        state.addTray(title: "Petit", centeredAt: CGPoint(x: 1000, y: 1000), columns: 2, rows: 1)
        let height = state.trays[0].size.height
        for piece in [1, 2, 3] {
            let id = state.groupID(ofPiece: piece)
            state.placeGroup(id, centeredAt: CGPoint(x: state.trays[0].frame.midX, y: state.trays[0].frame.maxY - 30))
            XCTAssertTrue(state.dropIntoTray(id))
        }
        let cell = TableLayout.cellSize(for: state.cut)
        XCTAssertEqual(state.trays[0].size.height, height + cell, accuracy: 0.001)
        XCTAssertEqual(state.pieceCount(in: state.trays[0]), 3)
    }

    func testHeaderHitTestingRenameAndRemove() {
        var state = makeState()
        let id = state.addTray(title: "Bac", centeredAt: CGPoint(x: 1000, y: 1000))
        let tray = state.trays[0]
        XCTAssertEqual(state.trayID(headerAt: CGPoint(x: tray.frame.midX, y: tray.frame.minY + 5)), id)
        XCTAssertNil(state.trayID(headerAt: CGPoint(x: tray.frame.midX, y: tray.frame.maxY - 5)))
        state.renameTray(id, to: "  Ciel  ")
        XCTAssertEqual(state.trays[0].title, "Ciel")
        state.renameTray(id, to: "   ")
        XCTAssertEqual(state.trays[0].title, "Ciel")
        state.moveTray(id, by: CGPoint(x: 10, y: 20))
        XCTAssertEqual(state.trays[0].origin.x, tray.origin.x + 10, accuracy: 0.001)
        state.removeTray(id)
        XCTAssertTrue(state.trays.isEmpty)
    }

    func testAutomaticTidyingKeepsManualTraysAndTheirPieces() {
        var state = makeState()
        let trayID = state.addTray(title: "Mes bleus", centeredAt: CGPoint(x: 0, y: 0))
        let kept = state.groupID(ofPiece: 7)
        state.placeGroup(kept, centeredAt: state.trays[0].frame.center)
        state.dropIntoTray(kept)
        let keptCenter = state.boardCenter(ofGroup: kept)!

        state.arrangeLoosePieces(.edgesApart, colors: [])
        XCTAssertEqual(state.trays.first?.id, trayID)
        XCTAssertEqual(state.trays.first?.title, "Mes bleus")
        XCTAssertEqual(state.boardCenter(ofGroup: kept)!, keptCenter)
        XCTAssertEqual(state.trays.map(\.pieceCount).dropFirst().reduce(0, +), 29)
        // Automatic trays get new ids and don't cover the manual one.
        XCTAssertEqual(Set(state.trays.map(\.id)).count, state.trays.count)
        for tray in state.trays.dropFirst() {
            XCTAssertFalse(tray.frame.intersects(state.trays[0].frame))
        }
    }
}

private extension CGRect {
    var center: CGPoint { CGPoint(x: midX, y: midY) }
}

final class FreeSpotTests: XCTestCase {
    private func scattered() -> PuzzleState {
        let cut = PuzzleCut.random(rows: 10, columns: 12, pieceSize: CGSize(width: 100, height: 80), seed: 9)
        return PuzzleState(cut: cut, allowsRotation: true, scatterIn: PuzzleState.defaultTable(for: cut), seed: 9)
    }

    private func assertClear(_ tray: PieceTray, in state: PuzzleState, file: StaticString = #filePath, line: UInt = #line) {
        let cell = TableLayout.cellSize(for: state.cut)
        let reach = tray.frame.insetBy(dx: -cell / 2, dy: -cell / 2)
        for piece in 0..<state.cut.pieceCount {
            XCTAssertFalse(reach.contains(state.boardCenter(ofPiece: piece)),
                           "piece \(piece) under the tray", file: file, line: line)
        }
        for other in state.trays where other.id != tray.id {
            XCTAssertFalse(other.frame.intersects(tray.frame), "overlaps \(other.title)", file: file, line: line)
        }
    }

    func testNewTrayAvoidsScatteredPieces() {
        var state = scattered()
        // The middle of the table is covered with pieces.
        let middle = CGPoint(x: PuzzleState.defaultTable(for: state.cut).midX,
                             y: PuzzleState.defaultTable(for: state.cut).midY)
        let id = state.addTray(title: "Bac 1", near: middle)
        assertClear(state.trays.first { $0.id == id }!, in: state)
    }

    func testTraysDoNotStackOnEachOther() {
        var state = scattered()
        let point = CGPoint(x: 0, y: 0)
        for number in 1...4 { state.addTray(title: "Bac \(number)", near: point) }
        XCTAssertEqual(state.trays.count, 4)
        for tray in state.trays { assertClear(tray, in: state) }
    }

    func testEmptyPlaceKeepsTheRequestedCentre() {
        var state = scattered()
        let far = CGPoint(x: 50_000, y: -50_000)
        let id = state.addTray(title: "Loin", near: far)
        let tray = state.trays.first { $0.id == id }!
        XCTAssertEqual(tray.frame.midX, far.x, accuracy: 0.001)
        XCTAssertEqual(tray.frame.midY, far.y, accuracy: 0.001)
    }

    func testFallsBackUnderTheTableWhenNothingIsFreeNearby() {
        var state = scattered()
        let middle = CGPoint(x: 600, y: 400)
        let spot = state.freeSpot(for: CGSize(width: 900, height: 600), near: middle, maximumRings: 0)
        XCTAssertGreaterThan(spot.y, state.contentBounds.maxY)
        let id = state.addTray(title: "Bac", near: middle)
        assertClear(state.trays.first { $0.id == id }!, in: state)
    }
}
