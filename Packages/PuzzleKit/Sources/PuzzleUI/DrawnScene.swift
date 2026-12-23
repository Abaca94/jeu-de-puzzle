import CoreGraphics
import Foundation

/// Original computer-generated views of famous places, shipped with the app at
/// the largest size `SourceImage` keeps (4096 pixels). They are 3D scenes
/// rendered by `Outils/rendus3d`, which can produce them again at any size.
/// Each one also exists as a sketch, traced from the same scene.
public enum DrawnScene: String, CaseIterable, Identifiable, Sendable {
    case montSaintMichel, eiffel, fuji, tajMahal, cervin, grandCanyon

    public enum Style: String, CaseIterable, Sendable {
        /// The realistic 3D picture.
        case render = "dessin"
        /// Grey pencil strokes over a sepia wash.
        case sketch = "croquis"
    }

    public var id: String { key(.render) }

    /// Names the picture's file, and tells the two versions of a place apart.
    public func key(_ style: Style) -> String { style.rawValue + "-" + rawValue }

    public func title(_ style: Style) -> String {
        style == .sketch ? title + ", croquis" : title
    }

    public var title: String {
        switch self {
        case .montSaintMichel: return "Le Mont-Saint-Michel à marée basse"
        case .eiffel: return "La tour Eiffel en automne"
        case .fuji: return "Le mont Fuji et les cerisiers"
        case .tajMahal: return "Le Taj Mahal à l'aube"
        case .cervin: return "Le Cervin et son lac"
        case .grandCanyon: return "Le Grand Canyon"
        }
    }

    /// Notice required by the elevation data behind the landscapes.
    public static let credits = "Relief du Cervin : produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved. Relief du Grand Canyon et du mont Fuji : Terrain Tiles (USGS 3DEP, SRTM)."

    /// From 1 to 5.
    public var difficulty: Int {
        switch self {
        case .fuji, .tajMahal: return 3
        case .montSaintMichel, .eiffel, .cervin, .grandCanyon: return 4
        }
    }

    /// From 1 to 5. Without colours to sort by, a sketch is one step harder.
    public func difficulty(_ style: Style) -> Int {
        style == .sketch ? min(5, difficulty + 1) : difficulty
    }

    /// The picture, or nil if its file is missing from the app.
    public func image(_ style: Style = .render, maxPixelSize: Int = 4096) -> CGImage? {
        guard let url = Bundle.module.url(forResource: key(style), withExtension: "jpg", subdirectory: "Dessins") else { return nil }
        return SourceImage.load(from: url, maxPixelSize: maxPixelSize)
    }
}
