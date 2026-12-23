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
        XCTAssertEqual(Set(MuseumArtwork.all.map(\.id)).count, MuseumArtwork.all.count)
        for artwork in MuseumArtwork.all {
            XCTAssertTrue((1...5).contains(artwork.difficulty))
            XCTAssertTrue(MuseumLibrary.file(for: artwork, small: false).lastPathComponent.hasSuffix(".jpg"))
            XCTAssertFalse(artwork.title.isEmpty)
            XCTAssertFalse(artwork.artist.isEmpty)
        }
    }

    func testCatalogueHasTheNewDetailedWorks() {
        XCTAssertEqual(MuseumArtwork.all.count, 89)
        XCTAssertEqual(MuseumArtwork.all(.paintings).count, 21)
        for id in [10481, 467642, 435724, 437654, 10154, 10497, 435839, 438822] {
            XCTAssertNotNil(MuseumArtwork.all.first { $0.metID == id }, "œuvre \(id) absente")
        }
    }

    func testMonumentsHaveTheirOwnSection() {
        let monuments = MuseumArtwork.all(.monuments)
        XCTAssertEqual(monuments.count, 23)
        XCTAssertTrue(monuments.contains { $0.metID == 910558 })
        XCTAssertFalse(MuseumArtwork.all(.paintings).contains { $0.metID == 437244 })
    }

    func testLandscapesHaveTheirOwnSection() {
        XCTAssertEqual(MuseumArtwork.all(.landscapes).count, 6)
        XCTAssertTrue(MuseumArtwork.all(.landscapes).allSatisfy { $0.sourceName == "Wikimedia Commons" })
    }

    func testAnonymousAndSpaceSections() {
        XCTAssertEqual(MuseumArtwork.all(.anonymous).count, 8)
        XCTAssertTrue(MuseumArtwork.all(.anonymous).allSatisfy { $0.metID != nil })
        XCTAssertEqual(MuseumArtwork.all(.space).count, 7)
        XCTAssertTrue(MuseumArtwork.all(.space).allSatisfy { $0.sourceName == "Wikimedia Commons" })
        XCTAssertEqual(MuseumArtwork.all(.nudes).count, 14)
        XCTAssertTrue(MuseumArtwork.all(.nudes).allSatisfy { $0.metID != nil })
        XCTAssertEqual(MuseumArtwork.all(.nudeSketches).count, 10)
        XCTAssertTrue(MuseumArtwork.all(.nudeSketches).allSatisfy { $0.metID != nil })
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
        let monets = MuseumArtwork.all.filter { $0.artist == "Claude Monet" && $0.metID != nil }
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

final class OtherSourcesTests: XCTestCase {
    func testEverySourceIsInTheCatalogue() {
        let all = MuseumArtwork.all
        XCTAssertTrue(all.contains { if case .artic = $0.source { return true }; return false })
        XCTAssertTrue(all.contains { $0.sourceName == "Rijksmuseum (via Wikimedia Commons)" })
        XCTAssertTrue(all.contains { $0.sourceName == "Paris Musées (via Wikimedia Commons)" })
        XCTAssertTrue(all.contains { $0.sourceName == "Wikimedia Commons" })
    }

    func testIdsAreSafeFileNames() {
        for artwork in MuseumArtwork.all {
            XCTAssertTrue(artwork.id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }, artwork.id)
            XCTAssertLessThanOrEqual(artwork.id.count, 90)
        }
        let met = MuseumArtwork(metID: 45434, title: "", artist: "", difficulty: 3)
        XCTAssertEqual(met.id, "met-45434")
        XCTAssertEqual(met.metID, 45434)
        let commons = MuseumArtwork(source: .commons(file: "Château de Chambord (1).jpg", collection: nil), title: "", artist: "", difficulty: 3)
        XCTAssertEqual(commons.id, "commons-Ch-teau-de-Chambord--1-")
        XCTAssertNil(commons.metID)
    }

    func testArticImageNeedsPublicDomain() throws {
        let free = try JSONDecoder().decode(ArticArtwork.self, from: Data("""
        {"data": {"is_public_domain": true, "image_id": "abc-123", "artist_display": "Seurat"}, "info": {}}
        """.utf8))
        XCTAssertEqual(try free.imageURL(width: 843).absoluteString, "https://www.artic.edu/iiif/2/abc-123/full/843,/0/default.jpg")
        let notFree = try JSONDecoder().decode(ArticArtwork.self, from: Data("""
        {"data": {"is_public_domain": false, "image_id": "abc"}}
        """.utf8))
        XCTAssertThrowsError(try notFree.imageURL(width: 843))
        let noImage = try JSONDecoder().decode(ArticArtwork.self, from: Data("""
        {"data": {"is_public_domain": true, "image_id": null}}
        """.utf8))
        XCTAssertThrowsError(try noImage.imageURL(width: 843))
    }

    private func commons(licence: String) throws -> CommonsFile {
        try JSONDecoder().decode(CommonsFile.self, from: Data("""
        {"batchcomplete": true, "query": {"pages": [{"ns": 6, "title": "File:A.jpg", "imageinfo": [{
          "url": "https://upload.wikimedia.org/a.jpg",
          "thumburl": "https://upload.wikimedia.org/thumb/a.jpg/2400px-a.jpg",
          "extmetadata": {
            "LicenseShortName": {"value": "\(licence)", "source": "commons-desc-page"},
            "Artist": {"value": "<a href=\\"//commons.wikimedia.org/wiki/User:X\\">Jean &amp; Marie</a>", "source": "commons-desc-page"},
            "Width": {"value": 4000}
          }}]}]}}
        """.utf8))
    }

    func testCommonsGivesTheResizedCopyAndTheCredit() throws {
        let file = try commons(licence: "CC BY-SA 4.0")
        XCTAssertEqual(try file.imageURL().absoluteString, "https://upload.wikimedia.org/thumb/a.jpg/2400px-a.jpg")
        XCTAssertEqual(file.credit, "Jean & Marie · CC BY-SA 4.0")
    }

    func testCommonsRefusesNonFreeLicences() throws {
        XCTAssertThrowsError(try commons(licence: "CC BY-NC-SA 4.0").imageURL())
        XCTAssertThrowsError(try commons(licence: "Fair use").imageURL())
        XCTAssertNoThrow(try commons(licence: "Public domain").imageURL())
        XCTAssertNoThrow(try commons(licence: "CC0").imageURL())
    }

    func testFreeLicences() {
        for licence in ["Public domain", "PD-old-100", "CC0", "CC BY 4.0", "CC BY-SA 3.0 IGO", "CC-BY-SA-2.5"] {
            XCTAssertTrue(CommonsFile.isFree(licence), licence)
        }
        for licence in ["CC BY-NC 4.0", "CC BY-ND 2.0", "CC BY-NC-SA 3.0", "All rights reserved", "Fair use"] {
            XCTAssertFalse(CommonsFile.isFree(licence), licence)
        }
    }

    func testMissingCommonsFile() throws {
        let file = try JSONDecoder().decode(CommonsFile.self, from: Data("""
        {"query": {"pages": [{"ns": 6, "title": "File:Nope.jpg", "missing": true}]}}
        """.utf8))
        XCTAssertThrowsError(try file.imageURL())
    }

    func testCommonsInfoAddress() throws {
        let url = try XCTUnwrap(MuseumLibrary.commonsInfoURL(file: "Château de Chambord.jpg", width: 600))
        XCTAssertEqual(url.host, "commons.wikimedia.org")
        let items = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertEqual(items.first { $0.name == "titles" }?.value, "File:Château de Chambord.jpg")
        XCTAssertEqual(items.first { $0.name == "iiurlwidth" }?.value, "600")
    }

    func testSourcesPerOrigin() {
        let artic = MuseumArtwork(source: .artic(27992), title: "", artist: "", difficulty: 5)
        XCTAssertEqual(MuseumLibrary.sources(for: artic, small: true), [.artic(width: 600)])
        XCTAssertEqual(MuseumLibrary.sources(for: artic, small: false).last, .artic(width: 843))
        let photo = MuseumArtwork(source: .commons(file: "A.jpg", collection: nil), title: "", artist: "", difficulty: 5)
        XCTAssertEqual(MuseumLibrary.sources(for: photo, small: true), [.commons(width: 500)])
        XCTAssertEqual(MuseumLibrary.sources(for: photo, small: false), [.commons(width: 3840), .commons(width: 1920)])
    }
}
