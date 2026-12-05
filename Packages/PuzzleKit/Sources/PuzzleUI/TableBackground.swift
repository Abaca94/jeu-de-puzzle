import SwiftUI

/// The colour of the table the pieces lie on. Chosen in the app and kept
/// between launches (`@AppStorage(TableBackground.storageKey)`).
public enum TableBackground: String, CaseIterable, Identifiable, Sendable {
    case mediumGray
    case lightGray
    case beige
    case lightWood
    case greenFelt
    case slateBlue
    case dark

    /// Mid grey: dark pieces and light pieces both stand out on it.
    public static let `default`: TableBackground = .mediumGray
    public static let storageKey = "tableBackground"
    /// Whether a thin line is drawn around every piece.
    public static let outlineStorageKey = "pieceOutline"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .mediumGray: "Gris moyen"
        case .lightGray: "Gris clair"
        case .beige: "Beige"
        case .lightWood: "Bois clair"
        case .greenFelt: "Feutre vert"
        case .slateBlue: "Bleu ardoise"
        case .dark: "Sombre"
        }
    }

    /// Red, green and blue, from 0 to 1.
    public var components: (red: Double, green: Double, blue: Double) {
        switch self {
        case .mediumGray: (0.50, 0.50, 0.50)
        case .lightGray: (0.80, 0.80, 0.79)
        case .beige: (0.87, 0.83, 0.75)
        case .lightWood: (0.76, 0.63, 0.47)
        case .greenFelt: (0.27, 0.42, 0.33)
        case .slateBlue: (0.36, 0.42, 0.50)
        case .dark: (0.16, 0.20, 0.18)
        }
    }

    public var color: Color {
        let c = components
        return Color(red: c.red, green: c.green, blue: c.blue)
    }

    /// Perceived brightness, from 0 (black) to 1 (white).
    public var luminance: Double {
        let c = components
        return 0.2126 * c.red + 0.7152 * c.green + 0.0722 * c.blue
    }

    /// True when black text and lines read better on it than white ones.
    public var isLight: Bool { luminance >= 0.45 }

    /// Colour for the frame, the trays, their labels and the piece outlines:
    /// black on a light table, white on a dark one.
    public var ink: Color { isLight ? .black : .white }

    /// Colour of selections: yellow on a dark table, deep orange on a light one.
    public var highlight: Color { isLight ? Color(red: 0.85, green: 0.33, blue: 0) : .yellow }
}
