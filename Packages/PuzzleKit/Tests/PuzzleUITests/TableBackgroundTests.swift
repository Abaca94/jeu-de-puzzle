import CoreGraphics
import PuzzleCore
import XCTest
@testable import PuzzleUI

final class TableBackgroundTests: XCTestCase {
    func testDefaultIsALighterNeutralTable() {
        XCTAssertEqual(TableBackground.default, .mediumGray)
        XCTAssertGreaterThan(TableBackground.default.luminance, TableBackground.dark.luminance + 0.25)
    }

    func testInkContrastsWithTheTable() {
        XCTAssertTrue(TableBackground.beige.isLight)
        XCTAssertTrue(TableBackground.lightGray.isLight)
        XCTAssertTrue(TableBackground.mediumGray.isLight)
        XCTAssertFalse(TableBackground.dark.isLight)
        XCTAssertFalse(TableBackground.greenFelt.isLight)
    }

    func testChoiceIsStoredByName() {
        for background in TableBackground.allCases {
            XCTAssertEqual(TableBackground(rawValue: background.rawValue), background)
            XCTAssertFalse(background.title.isEmpty)
        }
    }

    func testOutlinesAreCentredOnThePieceBody() {
        let cut = PuzzleCut.random(rows: 3, columns: 4, pieceSize: CGSize(width: 40, height: 40), seed: 7)
        let outlines = PuzzleGameModel.outlines(for: cut)
        XCTAssertEqual(outlines.count, cut.pieceCount)
        for outline in outlines {
            let box = outline.boundingRect
            // The body spans −20…20; knobs may stick out by up to the margin.
            XCTAssertLessThanOrEqual(box.minX, -20 + 0.001)
            XCTAssertGreaterThanOrEqual(box.minX, -20 - cut.knobMargin - 0.001)
            XCTAssertGreaterThanOrEqual(box.maxX, 20 - 0.001)
            XCTAssertLessThanOrEqual(box.maxY, 20 + cut.knobMargin + 0.001)
        }
    }
}
