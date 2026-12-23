import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import PuzzleUI

final class ArtworkTests: XCTestCase {
    /// Reads a few pixels back to check the picture isn't blank.
    private func distinctColors(in image: CGImage) -> Int {
        let side = 16
        var bytes = [UInt8](repeating: 0, count: side * side * 4)
        bytes.withUnsafeMutableBytes { buffer in
            let context = CGContext(data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8,
                                    bytesPerRow: side * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
        }
        var colors = Set<UInt32>()
        for i in stride(from: 0, to: bytes.count, by: 4) {
            // Coarse buckets, so tiny noise doesn't count as a new colour.
            colors.insert(UInt32(bytes[i] / 16) << 8 | UInt32(bytes[i + 1] / 16) << 4 | UInt32(bytes[i + 2] / 16))
        }
        return colors.count
    }

    func testEveryArtworkDrawsAtTheRequestedSize() {
        for artwork in PuzzleArtwork.allCases {
            let image = artwork.image(width: 300, height: 200)
            XCTAssertEqual(image.width, 300, artwork.title)
            XCTAssertEqual(image.height, 200, artwork.title)
            XCTAssertGreaterThan(distinctColors(in: image), 8, "\(artwork.title) looks blank")
            XCTAssertTrue((1...5).contains(artwork.difficulty))
            XCTAssertFalse(artwork.title.isEmpty)
        }
    }

    func testDrawnScenesAreShippedInHighDefinition() throws {
        for style in DrawnScene.Style.allCases {
            for scene in DrawnScene.allCases {
                let title = scene.title(style)
                let image = try XCTUnwrap(scene.image(style), title)
                XCTAssertEqual(image.width, 4096, title)
                XCTAssertGreaterThan(distinctColors(in: image), 8, "\(title) looks blank")
                XCTAssertEqual(try XCTUnwrap(scene.image(style, maxPixelSize: 600)).width, 600)
                XCTAssertTrue((1...5).contains(scene.difficulty(style)))
            }
        }
    }

    func testArtworkIsTheSameEachTime() {
        for artwork in PuzzleArtwork.allCases {
            let a = artwork.image(width: 120, height: 80).dataProvider!.data! as Data
            let b = artwork.image(width: 120, height: 80).dataProvider!.data! as Data
            XCTAssertEqual(a, b, artwork.title)
        }
    }

    func testLoadsAPictureFromMemory() throws {
        let original = PuzzleArtwork.sky.image(width: 200, height: 100)
        let data = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, original, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        let loaded = try XCTUnwrap(SourceImage.load(data: data as Data))
        XCTAssertEqual(loaded.width, 200)
        XCTAssertEqual(loaded.height, 100)
        XCTAssertNil(SourceImage.load(data: Data("pas une image".utf8)))
    }
}
