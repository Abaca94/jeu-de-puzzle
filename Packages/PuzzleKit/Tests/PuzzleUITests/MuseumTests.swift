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
            XCTAssertFalse(artwork.title.isEmpty)
            XCTAssertFalse(artwork.artist.isEmpty)
        }
    }

    func testCatalogueHasTheNewDetailedWorks() {
        XCTAssertEqual(MuseumArtwork.all.count, 22)
        XCTAssertEqual(MuseumArtwork.all(.paintings).count, 15)
        for id in [10481, 467642, 435724, 437654, 10154, 10497, 435839, 438822] {
            XCTAssertNotNil(MuseumArtwork.all.first { $0.metID == id }, "œuvre \(id) absente")
        }
    }

    func testMonumentsHaveTheirOwnSection() {
        let monuments = MuseumArtwork.all(.monuments)
        XCTAssertEqual(monuments.count, 7)
        XCTAssertTrue(monuments.contains { $0.metID == 910558 })
        XCTAssertFalse(MuseumArtwork.all(.paintings).contains { $0.metID == 437244 })
    }
}

final class MuseumSourcesTests: XCTestCase {
    func testWikimediaAddressIsEncoded() throws {
        let url = try XCTUnwrap(MuseumLibrary.wikimediaURL(file: "Claude Monet - Jardin à Sainte-Adresse.jpg", width: 2400))
        XCTAssertEqual(url.host, "commons.wikimedia.org")
        XCTAssertEqual(url.scheme, "https")
        XCTAssertTrue(url.absoluteString.contains("Special:FilePath/Claude_Monet_-_Jardin_%C3%A0_Sainte-Adresse.jpg"))
        XCTAssertTrue(url.absoluteString.hasSuffix("?width=2400"))
    }

    func testMonetsHaveABackupSource() {
        let monets = MuseumArtwork.all.filter { $0.artist == "Claude Monet" }
        XCTAssertEqual(monets.count, 2)
        for monet in monets {
            let full = MuseumLibrary.sources(for: monet, small: false)
            XCTAssertEqual(full.first, .met(small: false))
            XCTAssertEqual(full.last, .met(small: true))
            XCTAssertEqual(full.count, 3)
            XCTAssertEqual(MuseumLibrary.sources(for: monet, small: true).count, 2)
        }
    }

    func testWithoutBackupTheMetIsTriedFullThenSmall() {
        let hokusai = MuseumArtwork.all.first { $0.metID == 45434 }!
        XCTAssertEqual(MuseumLibrary.sources(for: hokusai, small: false), [.met(small: false), .met(small: true)])
        XCTAssertEqual(MuseumLibrary.sources(for: hokusai, small: true), [.met(small: true)])
    }
}
