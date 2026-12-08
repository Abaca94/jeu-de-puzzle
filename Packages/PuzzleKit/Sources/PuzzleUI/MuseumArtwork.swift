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
    /// The same public-domain image on Wikimedia Commons (file name), used
    /// when the Met's own image can't be fetched.
    public let wikimediaFile: String?
    /// The gallery section it is shown in.
    public let theme: Theme

    public enum Theme: Sendable {
        case paintings, monuments
    }

    public init(metID: Int, title: String, artist: String, difficulty: Int,
                wikimediaFile: String? = nil, theme: Theme = .paintings) {
        self.metID = metID
        self.title = title
        self.artist = artist
        self.difficulty = difficulty
        self.wikimediaFile = wikimediaFile
        self.theme = theme
    }

    /// The works of one gallery section.
    public static func all(_ theme: Theme) -> [MuseumArtwork] {
        all.filter { $0.theme == theme }
    }

    public var id: Int { metID }

    public static let credit = "The Metropolitan Museum of Art · domaine public (CC0)"

    public static let all: [MuseumArtwork] = [
        MuseumArtwork(metID: 437127, title: "Le Pont sur le bassin aux nymphéas", artist: "Claude Monet", difficulty: 4,
                      wikimediaFile: "Bridge over a Pond of Water Lilies MET DT1854.jpg"),
        MuseumArtwork(metID: 436535, title: "Champ de blé avec cyprès", artist: "Vincent van Gogh", difficulty: 4),
        MuseumArtwork(metID: 45434, title: "La Grande Vague de Kanagawa", artist: "Katsushika Hokusai", difficulty: 3),
        MuseumArtwork(metID: 437133, title: "Jardin à Sainte-Adresse", artist: "Claude Monet", difficulty: 3,
                      wikimediaFile: "Claude Monet - Jardin à Sainte-Adresse.jpg"),
        MuseumArtwork(metID: 436528, title: "Iris", artist: "Vincent van Gogh", difficulty: 4),
        MuseumArtwork(metID: 435809, title: "Les Moissonneurs", artist: "Pieter Bruegel l'Ancien", difficulty: 3),
        MuseumArtwork(metID: 437980, title: "Cyprès", artist: "Vincent van Gogh", difficulty: 5),
        // Ajouts de décembre 2026 : des œuvres très riches en détails, pour des puzzles difficiles.
        MuseumArtwork(metID: 10481, title: "Le Cœur des Andes", artist: "Frederic Edwin Church", difficulty: 5),
        MuseumArtwork(metID: 467642, title: "La Licorne captive (tapisserie)", artist: "Pays-Bas du Sud, vers 1500", difficulty: 5),
        MuseumArtwork(metID: 435724, title: "L'Adoration des Mages", artist: "Jérôme Bosch", difficulty: 5),
        MuseumArtwork(metID: 437654, title: "Parade de cirque", artist: "Georges Seurat", difficulty: 5),
        MuseumArtwork(metID: 10154, title: "Les Montagnes Rocheuses, pic Lander", artist: "Albert Bierstadt", difficulty: 4),
        MuseumArtwork(metID: 10497, title: "Le Méandre (The Oxbow)", artist: "Thomas Cole", difficulty: 4),
        MuseumArtwork(metID: 435839, title: "La Place Saint-Marc", artist: "Canaletto", difficulty: 4),
        MuseumArtwork(metID: 438822, title: "Le Repas du lion", artist: "Henri Rousseau", difficulty: 4),
        // Monuments.
        MuseumArtwork(metID: 437244, title: "Rome antique", artist: "Giovanni Paolo Panini", difficulty: 5, theme: .monuments),
        MuseumArtwork(metID: 437245, title: "Rome moderne", artist: "Giovanni Paolo Panini", difficulty: 5, theme: .monuments),
        MuseumArtwork(metID: 437246, title: "Intérieur de Saint-Pierre de Rome", artist: "Giovanni Paolo Panini", difficulty: 5, theme: .monuments),
        MuseumArtwork(metID: 910558, title: "Le Taj Mahal", artist: "Koodrutoollah", difficulty: 4, theme: .monuments),
        MuseumArtwork(metID: 437853, title: "Venise, depuis la Salute", artist: "William Turner", difficulty: 4, theme: .monuments),
        MuseumArtwork(metID: 436787, title: "Le Pont-Neuf", artist: "Johan Barthold Jongkind", difficulty: 4, theme: .monuments),
        MuseumArtwork(metID: 441357, title: "La Grande Pyramide de Gizeh", artist: "Adrien Dauzats", difficulty: 3, theme: .monuments),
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
    case notPublicDomain, noImage, badResponse, unavailable

    public var errorDescription: String? {
        switch self {
        case .notPublicDomain: return "Cette œuvre n'est pas dans le domaine public."
        case .noImage: return "Le musée ne propose pas d'image pour cette œuvre."
        case .badResponse: return "Le musée n'a pas répondu correctement. Vérifiez la connexion à Internet."
        case .unavailable: return "Ce tableau n'a pu être téléchargé depuis aucune source. Vérifiez la connexion à Internet et réessayez."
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

    /// Where to look for the picture, best first: the Met's full image, the
    /// Wikimedia Commons copy, then the Met's small image.
    static func sources(for artwork: MuseumArtwork, small: Bool) -> [Source] {
        var sources: [Source] = [.met(small: small)]
        if let file = artwork.wikimediaFile, let url = wikimediaURL(file: file, width: small ? 600 : 2400) {
            sources.append(.direct(url))
        }
        if !small { sources.append(.met(small: true)) }
        return sources
    }

    enum Source: Equatable {
        case met(small: Bool)
        case direct(URL)
    }

    /// A resized copy of a Commons file (Special:FilePath redirects to it).
    static func wikimediaURL(file: String, width: Int) -> URL? {
        var components = URLComponents(string: "https://commons.wikimedia.org/wiki/Special:FilePath/")!
        components.path += file.replacingOccurrences(of: " ", with: "_")
        components.queryItems = [URLQueryItem(name: "width", value: String(width))]
        return components.url
    }

    /// Identifies the app politely, as Wikimedia asks of every client.
    private static func request(_ url: URL) -> URLRequest {
        var request = URLRequest(url: url, timeoutInterval: 60)
        request.setValue("JeuDePuzzle/1.0 (app de puzzle Mac et iPad)", forHTTPHeaderField: "User-Agent")
        return request
    }

    private static func download(_ url: URL) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: request(url))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw MuseumError.badResponse }
        return data
    }

    private static func imageData(from source: Source, for artwork: MuseumArtwork) async throws -> Data {
        switch source {
        case .direct(let url):
            return try await download(url)
        case .met(let small):
            let json = try await download(URL(string: api + String(artwork.metID))!)
            let object = try JSONDecoder().decode(MetObject.self, from: json)
            return try await download(try object.imageURL(small: small))
        }
    }

    private static func localFile(for artwork: MuseumArtwork, small: Bool) async throws -> URL {
        let destination = file(for: artwork, small: small)
        if FileManager.default.fileExists(atPath: destination.path) { return destination }

        for source in sources(for: artwork, small: small) {
            // A source that fails or doesn't give a real picture: try the next one.
            guard let data = try? await imageData(from: source, for: artwork),
                  SourceImage.load(data: data, maxPixelSize: 64) != nil else { continue }
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: destination, options: .atomic)
            return destination
        }
        throw MuseumError.unavailable
    }
}
