import CoreGraphics
import XCTest
@testable import PuzzleUI

final class SavedImageTests: XCTestCase {
    func testPictureKeepsItsSizeThroughJPEG() throws {
        let picture = SourceImage.sample(width: 900, height: 600)
        let data = try XCTUnwrap(SourceImage.jpegData(of: picture))
        let decoded = try XCTUnwrap(SourceImage.decode(data))
        // The saved pieces were cut from this exact size.
        XCTAssertEqual(decoded.width, 900)
        XCTAssertEqual(decoded.height, 600)
    }

    func testThumbnailIsSmall() throws {
        let data = try XCTUnwrap(SourceImage.jpegData(of: SourceImage.sample(width: 1200, height: 800)))
        let thumbnail = try XCTUnwrap(SourceImage.decode(XCTUnwrap(SourceImage.thumbnailData(fromJPEG: data))))
        XCTAssertEqual(max(thumbnail.width, thumbnail.height), 360)
        XCTAssertEqual(thumbnail.width, 360)
    }
}

final class SharedGameTests: XCTestCase {
    func testFileNameIsSafe() {
        XCTAssertEqual(SharedGame.fileName(for: "Les Nymphéas"), "Les Nymphéas.puzzle")
        XCTAssertEqual(SharedGame.fileName(for: "a/b:c"), "a b c.puzzle")
        XCTAssertEqual(SharedGame.fileName(for: "  "), "Partie.puzzle")
    }
}
