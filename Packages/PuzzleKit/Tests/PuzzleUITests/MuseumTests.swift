import XCTest
@testable import PuzzleUI

final class MuseumTests: XCTestCase {
    private func object(_ json: String) throws -> MetObject {
        try JSONDecoder().decode(MetObject.self, from: Data(json.utf8))
    }

    func testReadsThePublicDomainImage() throws {
        let met = try object("""
        {"objectID": 1, "isPublicDomain": true, "title": "Cypresses",
         "primaryImage": "https://images.metmuseum.org/full.jpg",
         "primaryImageSmall": "https://images.metmuseum.org/small.jpg", "other": 3}
        """)
        XCTAssertEqual(try met.imageURL(small: false).absoluteString, "https://images.metmuseum.org/full.jpg")
        XCTAssertEqual(try met.imageURL(small: true).absoluteString, "https://images.metmuseum.org/small.jpg")
    }

    func testRefusesWorksThatAreNotPublicDomain() throws {
        let met = try object("""
        {"isPublicDomain": false, "primaryImage": "https://a/b.jpg", "primaryImageSmall": ""}
        """)
        XCTAssertThrowsError(try met.imageURL(small: false))
    }

    func testFallsBackToTheFullImageAndNeedsHTTPS() throws {
        let noSmall = try object("""
        {"isPublicDomain": true, "primaryImage": "https://a/full.jpg", "primaryImageSmall": ""}
        """)
        XCTAssertEqual(try noSmall.imageURL(small: true).absoluteString, "https://a/full.jpg")
        let empty = try object("""
        {"isPublicDomain": true, "primaryImage": "", "primaryImageSmall": ""}
        """)
        XCTAssertThrowsError(try empty.imageURL(small: false))
    }

    func testCatalogue() {
        XCTAssertEqual(Set(MuseumArtwork.all.map(\.metID)).count, MuseumArtwork.all.count)
        for artwork in MuseumArtwork.all {
            XCTAssertTrue((1...5).contains(artwork.difficulty))
            XCTAssertTrue(MuseumLibrary.file(for: artwork, small: false).lastPathComponent.hasSuffix(".jpg"))
        }
    }
}
