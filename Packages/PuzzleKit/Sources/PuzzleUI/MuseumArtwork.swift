import CoreGraphics
import Foundation

/// A painting from The Metropolitan Museum of Art's Open Access collection:
/// public domain, published under CC0, free to use in the app. Downloaded
/// the first time it is chosen, then kept on the device.
public struct MuseumArtwork: Identifiable, Hashable, Sendable {
    /// The Met's object number.
    public let metID: Int
    public let title: String
    public let artist: String
    /// From 1 to 5.
    public let difficulty: Int

    public var id: Int { metID }

    public static let credit = "The Metropolitan Museum of Art · domaine public (CC0)"

    public static let all: [MuseumArtwork] = [
        MuseumArtwork(metID: 437127, title: "Le Pont sur le bassin aux nymphéas", artist: "Claude Monet", difficulty: 4),
        MuseumArtwork(metID: 436535, title: "Champ de blé avec cyprès", artist: "Vincent van Gogh", difficulty: 4),
        MuseumArtwork(metID: 45434, title: "La Grande Vague de Kanagawa", artist: "Katsushika Hokusai", difficulty: 3),
        MuseumArtwork(metID: 437133, title: "Jardin à Sainte-Adresse", artist: "Claude Monet", difficulty: 3),
        MuseumArtwork(metID: 436528, title: "Iris", artist: "Vincent van Gogh", difficulty: 4),
        MuseumArtwork(metID: 435809, title: "Les Moissonneurs", artist: "Pieter Bruegel l'Ancien", difficulty: 3),
        MuseumArtwork(metID: 437980, title: "Cyprès", artist: "Vincent van Gogh", difficulty: 5),
    ]
}

/// What the Met's collection API says about an object (only what we use).
struct MetObject: Decodable, Sendable {
    var isPublicDomain: Bool
    var primaryImage: String
    var primaryImageSmall: String
    var title: String?

    /// The image to download, or an error when the object can't be used.
    func imageURL(small: Bool) throws -> URL {
        guard isPublicDomain else { throw MuseumError.notPublicDomain }
        let string = small && !primaryImageSmall.isEmpty ? primaryImageSmall : primaryImage
        guard let url = URL(string: string), url.scheme == "https" else { throw MuseumError.noImage }
        return url
    }
}

public enum MuseumError: LocalizedError, Sendable {
    case notPublicDomain, noImage, badResponse

    public var errorDescription: String? {
        switch self {
        case .notPublicDomain: return "Cette œuvre n'est pas dans le domaine public."
        case .noImage: return "Le musée ne propose pas d'image pour cette œuvre."
        case .badResponse: return "Le musée n'a pas répondu correctement. Vérifiez la connexion à Internet."
        }
    }
}

/// Downloads museum paintings and keeps them on the device.
public enum MuseumLibrary {
    private static let api = "https://collectionapi.metmuseum.org/public/collection/v1/objects/"

    static var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Tableaux", isDirectory: true)
    }

    static func file(for artwork: MuseumArtwork, small: Bool) -> URL {
        folder.appendingPathComponent("met-\(artwork.metID)\(small ? "-petit" : "").jpg")
    }

    /// Whether the full picture is already on the device.
    public static func isDownloaded(_ artwork: MuseumArtwork) -> Bool {
        FileManager.default.fileExists(atPath: file(for: artwork, small: false).path)
    }

    /// The painting, ready to cut (downloaded first if needed).
    public static func image(for artwork: MuseumArtwork) async throws -> CGImage {
        let url = try await localFile(for: artwork, small: false)
        guard let image = SourceImage.load(from: url) else { throw MuseumError.noImage }
        return image
    }

    /// A small version for the gallery.
    public static func preview(for artwork: MuseumArtwork) async throws -> CGImage {
        let url = try await localFile(for: artwork, small: true)
        guard let image = SourceImage.load(from: url, maxPixelSize: 600) else { throw MuseumError.noImage }
        return image
    }

    private static func localFile(for artwork: MuseumArtwork, small: Bool) async throws -> URL {
        let destination = file(for: artwork, small: small)
        if FileManager.default.fileExists(atPath: destination.path) { return destination }

        let (json, response) = try await URLSession.shared.data(from: URL(string: api + String(artwork.metID))!)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw MuseumError.badResponse }
        let object = try JSONDecoder().decode(MetObject.self, from: json)
        let (data, imageResponse) = try await URLSession.shared.data(from: try object.imageURL(small: small))
        guard (imageResponse as? HTTPURLResponse)?.statusCode == 200, SourceImage.load(data: data, maxPixelSize: 64) != nil
        else { throw MuseumError.badResponse }

        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: destination, options: .atomic)
        return destination
    }
}
