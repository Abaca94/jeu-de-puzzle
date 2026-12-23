import CoreGraphics
import Foundation

/// Original illustrations of famous places, shipped with the app at the
/// largest size `SourceImage` keeps (4096 pixels). They are drawn by
/// `Outils/dessins`, which can produce them again at any size.
public enum DrawnScene: String, CaseIterable, Identifiable, Sendable {
    case montSaintMichel, eiffel, fuji, tajMahal, cervin, grandCanyon

    public var id: String { "dessin-" + rawValue }

    public var title: String {
        switch self {
        case .montSaintMichel: return "Le Mont-Saint-Michel au couchant"
        case .eiffel: return "La tour Eiffel en automne"
        case .fuji: return "Le mont Fuji et les cerisiers"
        case .tajMahal: return "Le Taj Mahal à l'aube"
        case .cervin: return "Le Cervin en fleurs"
        case .grandCanyon: return "Le Grand Canyon"
        }
    }

    /// From 1 to 5.
    public var difficulty: Int {
        switch self {
        case .fuji, .tajMahal: return 3
        case .montSaintMichel, .eiffel, .cervin, .grandCanyon: return 4
        }
    }

    /// The picture, or nil if its file is missing from the app.
    public func image(maxPixelSize: Int = 4096) -> CGImage? {
        guard let url = Bundle.module.url(forResource: id, withExtension: "jpg", subdirectory: "Dessins") else { return nil }
        return SourceImage.load(from: url, maxPixelSize: maxPixelSize)
    }
}
