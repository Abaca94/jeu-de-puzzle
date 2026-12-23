import CoreGraphics
import Foundation

/// A picture from an open collection, downloaded the first time it is
/// chosen, then kept on the device. Every source is checked when the picture
/// is downloaded: a work that isn't free to use is refused.
public struct MuseumArtwork: Identifiable, Hashable, Sendable {
    /// Where the picture comes from.
    public enum Source: Hashable, Sendable {
        /// The Metropolitan Museum of Art (object number): public domain, CC0.
        case met(Int)
        /// The Art Institute of Chicago (artwork number): public domain, CC0.
        case artic(Int)
        /// A file on Wikimedia Commons. `collection` names the museum that
        /// published it there (Rijksmuseum, Paris Musées), if any. The author
        /// and licence are read from Commons when the picture is downloaded.
        case commons(file: String, collection: String?)
    }

    public let source: Source
    public let title: String
    public let artist: String
    /// From 1 to 5.
    public let difficulty: Int
    /// For a Met painting, the same public-domain image on Wikimedia Commons
    /// (file name), used when the Met's own image can't be fetched.
    public let wikimediaFile: String?
    /// The gallery section it is shown in.
    public let theme: Theme

    public enum Theme: Sendable {
        case paintings, monuments, landscapes, anonymous, space, nudes, nudeSketches
    }

    public init(source: Source, title: String, artist: String, difficulty: Int,
                wikimediaFile: String? = nil, theme: Theme = .paintings) {
        self.source = source
        self.title = title
        self.artist = artist
        self.difficulty = difficulty
        self.wikimediaFile = wikimediaFile
        self.theme = theme
    }

    public init(metID: Int, title: String, artist: String, difficulty: Int,
                wikimediaFile: String? = nil, theme: Theme = .paintings) {
        self.init(source: .met(metID), title: title, artist: artist, difficulty: difficulty,
                  wikimediaFile: wikimediaFile, theme: theme)
    }

    /// Also the name of the downloaded file.
    public var id: String {
        switch source {
        case .met(let number): return "met-\(number)"
        case .artic(let number): return "artic-\(number)"
        case .commons(let file, _):
            let base = (file as NSString).deletingPathExtension
            let safe = base.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) && $0.isASCII ? Character($0) : "-" }
            return "commons-" + String(String(safe).prefix(80))
        }
    }

    /// The Met's object number, for a Met painting.
    public var metID: Int? {
        if case .met(let number) = source { return number }
        return nil
    }

    /// Who published the picture, for the gallery.
    public var sourceName: String {
        switch source {
        case .met: return "Metropolitan Museum of Art"
        case .artic: return "Art Institute of Chicago"
        case .commons(_, let collection?): return collection + " (via Wikimedia Commons)"
        case .commons(_, nil): return "Wikimedia Commons"
        }
    }

    /// The works of one gallery section.
    public static func all(_ theme: Theme) -> [MuseumArtwork] {
        all.filter { $0.theme == theme }
    }

    public static let credit = "Œuvres du domaine public (Met, Art Institute of Chicago, Rijksmuseum, Paris Musées) et photos libres de Wikimedia Commons, dont l'auteur et la licence s'affichent sous chaque image"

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
        // Art Institute of Chicago (domaine public, CC0).
        MuseumArtwork(source: .artic(27992), title: "Un dimanche à la Grande Jatte", artist: "Georges Seurat", difficulty: 5),
        MuseumArtwork(source: .artic(20684), title: "Rue de Paris, temps de pluie", artist: "Gustave Caillebotte", difficulty: 4),
        MuseumArtwork(source: .artic(16571), title: "La Gare Saint-Lazare", artist: "Claude Monet", difficulty: 4),
        MuseumArtwork(source: .artic(28560), title: "La Chambre", artist: "Vincent van Gogh", difficulty: 3),
        // Rijksmuseum (domaine public, CC0), via Wikimedia Commons.
        MuseumArtwork(source: .commons(file: "Avercamp, Hendrick - Winterlandschap met schaatsers - SK-A-1718.jpg", collection: "Rijksmuseum"),
                      title: "Paysage d'hiver avec patineurs", artist: "Hendrick Avercamp", difficulty: 5),
        MuseumArtwork(source: .commons(file: "The Night Watch.jpg", collection: "Rijksmuseum"),
                      title: "La Ronde de nuit", artist: "Rembrandt", difficulty: 5),
        // Monuments.
        MuseumArtwork(metID: 437244, title: "Rome antique", artist: "Giovanni Paolo Panini", difficulty: 5, theme: .monuments),
        MuseumArtwork(metID: 437245, title: "Rome moderne", artist: "Giovanni Paolo Panini", difficulty: 5, theme: .monuments),
        MuseumArtwork(metID: 437246, title: "Intérieur de Saint-Pierre de Rome", artist: "Giovanni Paolo Panini", difficulty: 5, theme: .monuments),
        MuseumArtwork(metID: 910558, title: "Le Taj Mahal", artist: "Koodrutoollah", difficulty: 4, theme: .monuments),
        MuseumArtwork(metID: 437853, title: "Venise, depuis la Salute", artist: "William Turner", difficulty: 4, theme: .monuments),
        MuseumArtwork(metID: 436787, title: "Le Pont-Neuf", artist: "Johan Barthold Jongkind", difficulty: 4, theme: .monuments),
        MuseumArtwork(metID: 441357, title: "La Grande Pyramide de Gizeh", artist: "Adrien Dauzats", difficulty: 3, theme: .monuments),
        MuseumArtwork(source: .artic(16584), title: "Le Parlement de Londres", artist: "Claude Monet", difficulty: 5, theme: .monuments),
        MuseumArtwork(source: .artic(57048), title: "Le Vieux Temple", artist: "Hubert Robert", difficulty: 4, theme: .monuments),
        MuseumArtwork(source: .artic(57051), title: "Les Fontaines", artist: "Hubert Robert", difficulty: 4, theme: .monuments),
        MuseumArtwork(source: .commons(file: "De Gouden Bocht in de Herengracht in Amsterdam vanuit het westen Rijksmuseum SK-A-4750.jpeg", collection: "Rijksmuseum"),
                      title: "Le Herengracht, Amsterdam", artist: "Gerrit Berckheyde", difficulty: 4, theme: .monuments),
        MuseumArtwork(source: .commons(file: "Fédor Hoffbauer - Vue panoramique de Paris en 1588, depuis les toits du Louvre, avec le Pont-Neuf en construction - P155 - Musée Carnavalet.jpg", collection: "Paris Musées"),
                      title: "Paris en 1588, vu du Louvre", artist: "Fédor Hoffbauer", difficulty: 5, theme: .monuments),
        MuseumArtwork(source: .commons(file: "Nicolas Jean-Baptiste Raguenet - Le Pont-Neuf et la Pompe de la Samaritaine, vus du quai de la Mégisserie - P269 - Musée Carnavalet.jpg", collection: "Paris Musées"),
                      title: "Le Pont-Neuf et la Samaritaine", artist: "Nicolas Raguenet", difficulty: 4, theme: .monuments),
        // Photos de Wikimedia Commons (licences libres, auteur affiché).
        MuseumArtwork(source: .commons(file: "Mont Saint-Michel, France ESA394286.jpg", collection: nil),
                      title: "Le Mont-Saint-Michel vu de l'espace", artist: "Photo", difficulty: 4, theme: .monuments),
        MuseumArtwork(source: .commons(file: "Facade of Notre-Dame de Paris.jpg", collection: nil),
                      title: "Notre-Dame de Paris", artist: "Photo", difficulty: 5, theme: .monuments),
        MuseumArtwork(source: .commons(file: "Aerial image of Château de Chambord (view from the southeast).jpg", collection: nil),
                      title: "Le château de Chambord", artist: "Photo", difficulty: 4, theme: .monuments),
        MuseumArtwork(source: .commons(file: "Interior Sagrada Familia - Columnas cúpula central.jpg", collection: nil),
                      title: "La Sagrada Família, intérieur", artist: "Photo", difficulty: 5, theme: .monuments),
        MuseumArtwork(source: .commons(file: "Schloss Neuschwanstein 2013.jpg", collection: nil),
                      title: "Le château de Neuschwanstein", artist: "Photo", difficulty: 4, theme: .monuments),
        MuseumArtwork(source: .commons(file: "Rome (IT), Kolosseum -- 2013 -- 3379-86.jpg", collection: nil),
                      title: "Le Colisée, Rome", artist: "Photo", difficulty: 4, theme: .monuments),
        MuseumArtwork(source: .commons(file: "80 - Machu Picchu - Juin 2009 - edit.2.jpg", collection: nil),
                      title: "Le Machu Picchu", artist: "Photo", difficulty: 5, theme: .monuments),
        MuseumArtwork(source: .commons(file: "St Paul's Cathedral Nave, London, UK - Diliff.jpg", collection: nil),
                      title: "La cathédrale Saint-Paul, Londres", artist: "Photo", difficulty: 5, theme: .monuments),
        MuseumArtwork(source: .commons(file: "York Minster Nave 1, Nth Yorkshire, UK - Diliff.jpg", collection: nil),
                      title: "La cathédrale d'York, la nef", artist: "Photo", difficulty: 5, theme: .monuments),
        MuseumArtwork(source: .commons(file: "Saint Basil's Cathedral in Moscow.jpg", collection: nil),
                      title: "La cathédrale Saint-Basile, Moscou", artist: "Photo", difficulty: 4, theme: .monuments),
        // Paysages célèbres : photos de Wikimedia Commons (licences libres, auteur affiché).
        MuseumArtwork(source: .commons(file: "Half Dome from Glacier Point, Yosemite NP - Diliff.jpg", collection: nil),
                      title: "Le Half Dome, Yosemite", artist: "Photo", difficulty: 5, theme: .landscapes),
        MuseumArtwork(source: .commons(file: "Tunnel View, Yosemite Valley, Yosemite NP - Diliff.jpg", collection: nil),
                      title: "La vallée de Yosemite", artist: "Photo", difficulty: 5, theme: .landscapes),
        MuseumArtwork(source: .commons(file: "1 moraine lake pano 2019.jpg", collection: nil),
                      title: "Le lac Moraine, Canada", artist: "Photo", difficulty: 4, theme: .landscapes),
        MuseumArtwork(source: .commons(file: "Manarola NW Cinque Terre Sep23 A7C 07233.jpg", collection: nil),
                      title: "Manarola, Cinque Terre", artist: "Photo", difficulty: 4, theme: .landscapes),
        MuseumArtwork(source: .commons(file: "1 hallstatt austria.jpg", collection: nil),
                      title: "Hallstatt, Autriche", artist: "Photo", difficulty: 4, theme: .landscapes),
        MuseumArtwork(source: .commons(file: "Mount Fuji (Unsplash).jpg", collection: nil),
                      title: "Le mont Fuji", artist: "Photo", difficulty: 4, theme: .landscapes),
        // Œuvres anonymes du Met (tapisseries, paravents, tapis), très détaillées.
        MuseumArtwork(metID: 467637, title: "Les Chasseurs entrent dans le bois", artist: "Tapisserie de la Licorne, anonyme", difficulty: 5, theme: .anonymous),
        MuseumArtwork(metID: 467638, title: "La Licorne purifie l'eau", artist: "Tapisserie de la Licorne, anonyme", difficulty: 5, theme: .anonymous),
        MuseumArtwork(metID: 467640, title: "La Licorne se défend", artist: "Tapisserie de la Licorne, anonyme", difficulty: 5, theme: .anonymous),
        MuseumArtwork(metID: 671027, title: "Cinquante-quatre scènes du Dit du Genji", artist: "Paravent japonais, anonyme", difficulty: 5, theme: .anonymous),
        MuseumArtwork(metID: 45421, title: "Scènes du Dit du Genji", artist: "Paravent japonais, anonyme", difficulty: 4, theme: .anonymous),
        MuseumArtwork(metID: 450509, title: "Le Tapis de l'empereur", artist: "Tapis persan, anonyme", difficulty: 5, theme: .anonymous),
        MuseumArtwork(metID: 446635, title: "Tapis « millefleurs »", artist: "Tapis indien, anonyme", difficulty: 5, theme: .anonymous),
        MuseumArtwork(metID: 452197, title: "Tapis aux iris et aux tulipes", artist: "Tapis indien, anonyme", difficulty: 4, theme: .anonymous),
        // Espace : photos de la NASA et de l'ESA (Wikimedia Commons), en très haute définition.
        MuseumArtwork(source: .commons(file: "Pillars of Creation (NIRCam Image).jpg", collection: nil),
                      title: "Les Piliers de la création", artist: "Télescope James Webb", difficulty: 4, theme: .space),
        MuseumArtwork(source: .commons(file: "NASA’s Webb Reveals Cosmic Cliffs, Glittering Landscape of Star Birth.jpg", collection: nil),
                      title: "Les Falaises cosmiques de la Carène", artist: "Télescope James Webb", difficulty: 4, theme: .space),
        MuseumArtwork(source: .commons(file: "Stephan's Quintet taken by James Webb Space Telescope.jpg", collection: nil),
                      title: "Le Quintette de Stephan", artist: "Télescope James Webb", difficulty: 4, theme: .space),
        MuseumArtwork(source: .commons(file: "Southern Ring Nebula by Webb Telescope (2022).jpg", collection: nil),
                      title: "La Nébuleuse de l'anneau austral", artist: "Télescope James Webb", difficulty: 4, theme: .space),
        MuseumArtwork(source: .commons(file: "Hubble ultra deep field high rez.jpg", collection: nil),
                      title: "Le Champ ultra-profond de Hubble", artist: "Télescope Hubble", difficulty: 5, theme: .space),
        MuseumArtwork(source: .commons(file: "Andromeda Galaxy M31 - Heic1502a 10k.jpg", collection: nil),
                      title: "La Galaxie d'Andromède", artist: "Télescope Hubble", difficulty: 5, theme: .space),
        MuseumArtwork(source: .commons(file: "ISS-45 StoryOfWater, Great Barrier Reef, Australia.jpg", collection: nil),
                      title: "La Grande Barrière de corail vue de l'espace", artist: "Station spatiale internationale", difficulty: 4, theme: .space),
        // Nus dans l'art (Met, domaine public).
        MuseumArtwork(metID: 435831, title: "La Naissance de Vénus", artist: "Alexandre Cabanel", difficulty: 4, theme: .nudes),
        MuseumArtwork(metID: 436002, title: "La Femme au perroquet", artist: "Gustave Courbet", difficulty: 4, theme: .nudes),
        MuseumArtwork(metID: 436003, title: "La Jeune Baigneuse", artist: "Gustave Courbet", difficulty: 4, theme: .nudes),
        MuseumArtwork(metID: 436708, title: "Odalisque en grisaille", artist: "Jean Auguste Dominique Ingres", difficulty: 4, theme: .nudes),
        MuseumArtwork(metID: 437827, title: "Vénus et le joueur de luth", artist: "Titien", difficulty: 4, theme: .nudes),
        MuseumArtwork(metID: 437826, title: "Vénus et Adonis", artist: "Titien", difficulty: 4, theme: .nudes),
        MuseumArtwork(metID: 436037, title: "Le Jugement de Pâris", artist: "Lucas Cranach l'Ancien", difficulty: 4, theme: .nudes),
        MuseumArtwork(metID: 436483, title: "Pygmalion et Galatée", artist: "Jean-Léon Gérôme", difficulty: 4, theme: .nudes),
        // Photographies d'atelier des années 1850 (Met, domaine public).
        MuseumArtwork(metID: 283115, title: "Nu assis (photographie, 1853)", artist: "Eugène Durieu", difficulty: 3, theme: .nudes),
        MuseumArtwork(metID: 283114, title: "Nu allongé (photographie, 1851)", artist: "Julien Vallou de Villeneuve", difficulty: 3, theme: .nudes),
        MuseumArtwork(metID: 266982, title: "Nu allongé de profil (photographie, 1853)", artist: "Julien Vallou de Villeneuve", difficulty: 3, theme: .nudes),
        MuseumArtwork(metID: 266981, title: "Nu debout (photographie, 1853)", artist: "Julien Vallou de Villeneuve", difficulty: 3, theme: .nudes),
        MuseumArtwork(metID: 266980, title: "Nu couché (photographie, 1853)", artist: "Julien Vallou de Villeneuve", difficulty: 3, theme: .nudes),
        MuseumArtwork(metID: 282039, title: "Odalisque allongée (photographie, 1858)", artist: "Roger Fenton", difficulty: 3, theme: .nudes),
        // Croquis et gravures de nus (Met, domaine public).
        MuseumArtwork(metID: 336379, title: "Femme nue assise (sanguine, 1742)", artist: "François Boucher", difficulty: 4, theme: .nudeSketches),
        MuseumArtwork(metID: 333808, title: "Baigneuse s'essuyant (fusain et pastel, 1883)", artist: "Edgar Degas", difficulty: 4, theme: .nudeSketches),
        MuseumArtwork(metID: 334223, title: "Baigneuse s'essuyant (fusain et pastel, 1892)", artist: "Edgar Degas", difficulty: 4, theme: .nudeSketches),
        MuseumArtwork(metID: 337659, title: "Femme nue debout (mine de plomb)", artist: "Henri Lehmann", difficulty: 5, theme: .nudeSketches),
        MuseumArtwork(metID: 459455, title: "Femme nue assise (pierre noire et craie blanche)", artist: "Domenico Tintoretto", difficulty: 5, theme: .nudeSketches),
        MuseumArtwork(metID: 459448, title: "Femme nue allongée (pierre noire et craie blanche)", artist: "Domenico Tintoretto", difficulty: 5, theme: .nudeSketches),
        MuseumArtwork(metID: 717188, title: "Femme nue debout (gravure à la sanguine)", artist: "Gilles-Antoine Demarteau", difficulty: 4, theme: .nudeSketches),
        MuseumArtwork(metID: 394648, title: "Étude de nu allongé (gravure)", artist: "Jean Edme Nochez", difficulty: 4, theme: .nudeSketches),
        MuseumArtwork(metID: 337063, title: "Femme nue allongée (eau-forte, 1658)", artist: "Rembrandt", difficulty: 5, theme: .nudeSketches),
        MuseumArtwork(metID: 392070, title: "Femme se baignant les pieds (eau-forte, 1658)", artist: "Rembrandt", difficulty: 5, theme: .nudeSketches),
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

/// What the Art Institute of Chicago's API says about an artwork.
struct ArticArtwork: Decodable, Sendable {
    struct Fields: Decodable, Sendable {
        var is_public_domain: Bool
        var image_id: String?
        var artist_display: String?
    }
    var data: Fields

    /// The IIIF picture, `width` pixels wide.
    func imageURL(width: Int) throws -> URL {
        guard data.is_public_domain else { throw MuseumError.notPublicDomain }
        guard let imageID = data.image_id, !imageID.isEmpty,
              let url = URL(string: "https://www.artic.edu/iiif/2/\(imageID)/full/\(width),/0/default.jpg")
        else { throw MuseumError.noImage }
        return url
    }
}

/// What Wikimedia Commons says about a file: where a resized copy is, who
/// made it and under which licence.
struct CommonsFile: Decodable, Sendable {
    struct Query: Decodable, Sendable { var pages: [Page] }
    struct Page: Decodable, Sendable {
        var missing: Bool?
        var imageinfo: [Info]?
    }
    struct Info: Decodable, Sendable {
        var url: String
        var thumburl: String?
        var extmetadata: [String: Value]?
    }
    struct Value: Decodable, Sendable {
        var value: String?
        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: Key.self)
            // Commons sometimes sends numbers or booleans: only text is kept.
            value = try? container.decode(String.self, forKey: .value)
        }
        enum Key: String, CodingKey { case value }
    }
    var query: Query

    private var info: Info? { query.pages.first?.imageinfo?.first }

    private func metadata(_ key: String) -> String? {
        guard let raw = info?.extmetadata?[key]?.value else { return nil }
        let text = raw.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&#039;", with: "'")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    var licence: String? { metadata("LicenseShortName") }
    var author: String? { metadata("Artist") }

    /// Public domain, CC0, CC BY and CC BY-SA can be used in the app; a
    /// licence that forbids changes or commercial use can't.
    static func isFree(_ licence: String) -> Bool {
        let text = licence.lowercased()
        for refused in ["-nc", "-nd", " nc", " nd", "non-commercial", "noncommercial", "fair use"] where text.contains(refused) {
            return false
        }
        return text.contains("public domain") || text.hasPrefix("pd") || text.hasPrefix("cc0")
            || text.hasPrefix("cc by") || text.hasPrefix("cc-by") || text.contains("no restrictions")
    }

    /// The picture to download, or an error when it can't be used.
    func imageURL() throws -> URL {
        guard let info, query.pages.first?.missing != true else { throw MuseumError.noImage }
        guard let licence, Self.isFree(licence) else { throw MuseumError.notPublicDomain }
        guard let url = URL(string: info.thumburl ?? info.url), url.scheme == "https" else { throw MuseumError.noImage }
        return url
    }

    /// What to show under the picture: author and licence.
    var credit: String {
        [author.map { String($0.prefix(80)) }, licence].compactMap { $0 }.joined(separator: " · ")
    }
}

public enum MuseumError: LocalizedError, Sendable {
    case notPublicDomain, noImage, badResponse, unavailable

    public var errorDescription: String? {
        switch self {
        case .notPublicDomain: return "Cette image n'est pas libre de droits."
        case .noImage: return "La source ne propose pas d'image pour cette œuvre."
        case .badResponse: return "La source n'a pas répondu correctement. Vérifiez la connexion à Internet."
        case .unavailable: return "Cette image n'a pu être téléchargée depuis aucune source. Vérifiez la connexion à Internet et réessayez."
        }
    }
}

/// Downloads the pictures and keeps them on the device.
public enum MuseumLibrary {
    private static let metAPI = "https://collectionapi.metmuseum.org/public/collection/v1/objects/"
    private static let articAPI = "https://api.artic.edu/api/v1/artworks/"

    static var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Tableaux", isDirectory: true)
    }

    static func file(for artwork: MuseumArtwork, small: Bool) -> URL {
        folder.appendingPathComponent("\(artwork.id)\(small ? "-petit" : "").jpg")
    }

    /// Where the author and licence of a Commons picture are kept.
    static func creditFile(for artwork: MuseumArtwork) -> URL {
        folder.appendingPathComponent("\(artwork.id)-credit.txt")
    }

    /// Author and licence of a downloaded Commons picture, to show with it.
    public static func credit(for artwork: MuseumArtwork) -> String? {
        try? String(contentsOf: creditFile(for: artwork), encoding: .utf8)
    }

    /// Whether the full picture is already on the device.
    public static func isDownloaded(_ artwork: MuseumArtwork) -> Bool {
        FileManager.default.fileExists(atPath: file(for: artwork, small: false).path)
    }

    /// The picture, ready to cut (downloaded first if needed).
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

    /// Wikimedia only serves its standard widths reliably (others may be
    /// refused with an error 429). 3840 is the largest, close to the 4096
    /// pixels that `SourceImage` keeps.
    static let commonsPreviewWidth = 500
    static let commonsFullWidths = [3840, 1920]

    /// Where to look for the picture, best first.
    static func sources(for artwork: MuseumArtwork, small: Bool) -> [Source] {
        switch artwork.source {
        case .met:
            // The Met's full image, the Wikimedia Commons copy, then the Met's small image.
            var sources: [Source] = [.met(small: small)]
            if let file = artwork.wikimediaFile, let url = wikimediaURL(file: file, width: small ? commonsPreviewWidth : commonsFullWidths[0]) {
                sources.append(.direct(url))
            }
            if !small { sources.append(.met(small: true)) }
            return sources
        case .artic:
            // 843 pixels is the size the museum guarantees; bigger is tried first.
            return small ? [.artic(width: 600)] : [.artic(width: 3000), .artic(width: 1686), .artic(width: 843)]
        case .commons:
            return small ? [.commons(width: commonsPreviewWidth)] : commonsFullWidths.map { .commons(width: $0) }
        }
    }

    enum Source: Equatable {
        case met(small: Bool)
        case artic(width: Int)
        case commons(width: Int)
        case direct(URL)
    }

    /// A resized copy of a Commons file (Special:FilePath redirects to it).
    static func wikimediaURL(file: String, width: Int) -> URL? {
        var components = URLComponents(string: "https://commons.wikimedia.org/wiki/Special:FilePath/")!
        components.path += file.replacingOccurrences(of: " ", with: "_")
        components.queryItems = [URLQueryItem(name: "width", value: String(width))]
        return components.url
    }

    /// The Commons API address that describes a file and gives a copy
    /// `width` pixels wide (or the original, when it is smaller).
    static func commonsInfoURL(file: String, width: Int) -> URL? {
        var components = URLComponents(string: "https://commons.wikimedia.org/w/api.php")!
        components.queryItems = [
            URLQueryItem(name: "action", value: "query"),
            URLQueryItem(name: "format", value: "json"),
            URLQueryItem(name: "formatversion", value: "2"),
            URLQueryItem(name: "prop", value: "imageinfo"),
            URLQueryItem(name: "iiprop", value: "url|extmetadata"),
            URLQueryItem(name: "iiextmetadatafilter", value: "LicenseShortName|Artist"),
            URLQueryItem(name: "iiurlwidth", value: String(width)),
            URLQueryItem(name: "titles", value: "File:" + file),
        ]
        return components.url
    }

    /// Identifies the app politely, as Wikimedia and the Art Institute ask of every client.
    private static func request(_ url: URL) -> URLRequest {
        var request = URLRequest(url: url, timeoutInterval: 60)
        request.setValue("JeuDePuzzle/1.0 (app de puzzle Mac et iPad)", forHTTPHeaderField: "User-Agent")
        request.setValue("JeuDePuzzle/1.0 (app de puzzle Mac et iPad)", forHTTPHeaderField: "AIC-User-Agent")
        return request
    }

    private static func download(_ url: URL) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: request(url))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw MuseumError.badResponse }
        return data
    }

    /// The picture's bytes, and for a Commons file its author and licence.
    private static func imageData(from source: Source, for artwork: MuseumArtwork) async throws -> (Data, String?) {
        switch (source, artwork.source) {
        case (.direct(let url), _):
            return (try await download(url), nil)
        case (.met(let small), .met(let number)):
            let json = try await download(URL(string: metAPI + String(number))!)
            let object = try JSONDecoder().decode(MetObject.self, from: json)
            return (try await download(try object.imageURL(small: small)), nil)
        case (.artic(let width), .artic(let number)):
            let json = try await download(URL(string: articAPI + String(number) + "?fields=is_public_domain,image_id,artist_display")!)
            let object = try JSONDecoder().decode(ArticArtwork.self, from: json)
            return (try await download(try object.imageURL(width: width)), nil)
        case (.commons(let width), .commons(let file, _)):
            guard let api = commonsInfoURL(file: file, width: width) else { throw MuseumError.noImage }
            let info = try JSONDecoder().decode(CommonsFile.self, from: try await download(api))
            return (try await download(try info.imageURL()), info.credit)
        default:
            throw MuseumError.noImage
        }
    }

    private static func localFile(for artwork: MuseumArtwork, small: Bool) async throws -> URL {
        let destination = file(for: artwork, small: small)
        if FileManager.default.fileExists(atPath: destination.path) { return destination }

        var refused = false
        for source in sources(for: artwork, small: small) {
            // A source that fails or doesn't give a real picture: try the next one.
            let result: (Data, String?)
            do {
                result = try await imageData(from: source, for: artwork)
            } catch MuseumError.notPublicDomain {
                refused = true
                continue
            } catch {
                continue
            }
            let (data, credit) = result
            guard SourceImage.load(data: data, maxPixelSize: 64) != nil else { continue }
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: destination, options: .atomic)
            if let credit, !credit.isEmpty {
                try? credit.write(to: creditFile(for: artwork), atomically: true, encoding: .utf8)
            }
            return destination
        }
        throw refused ? MuseumError.notPublicDomain : MuseumError.unavailable
    }
}
