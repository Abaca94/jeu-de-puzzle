import Foundation

/// The colour families pieces are sorted into, in the order their trays are
/// laid out on the table.
public enum ColorFamily: Int, CaseIterable, Codable, Comparable, Sendable {
    case red, orange, yellow, green, teal, blue, purple, pink, white, gray, black

    public static func < (lhs: ColorFamily, rhs: ColorFamily) -> Bool { lhs.rawValue < rhs.rawValue }

    /// Name shown on the trays.
    public var name: String {
        switch self {
        case .red: return "Rouges"
        case .orange: return "Oranges et bruns"
        case .yellow: return "Jaunes"
        case .green: return "Verts"
        case .teal: return "Turquoises"
        case .blue: return "Bleus"
        case .purple: return "Violets"
        case .pink: return "Roses"
        case .white: return "Clairs"
        case .gray: return "Gris"
        case .black: return "Sombres"
        }
    }

    public var isChromatic: Bool { rawValue < ColorFamily.white.rawValue }

    /// Hue, saturation and brightness all in 0...1.
    public init(hue: Double, saturation: Double, brightness: Double) {
        if brightness < 0.22 {
            self = .black
        } else if saturation < 0.18 {
            self = brightness > 0.78 ? .white : .gray
        } else {
            let degrees = (hue - hue.rounded(.down)) * 360
            switch degrees {
            case ..<15: self = .red
            case ..<40: self = .orange
            case ..<70: self = .yellow
            case ..<165: self = .green
            case ..<195: self = .teal
            case ..<255: self = .blue
            case ..<290: self = .purple
            case ..<345: self = .pink
            default: self = .red
            }
        }
    }
}

/// The main colour of a piece: the colour family most of its pixels belong
/// to, and the average colour of those pixels.
public struct PieceColor: Codable, Hashable, Sendable {
    public var hue: Double
    public var saturation: Double
    public var brightness: Double

    public init(hue: Double, saturation: Double, brightness: Double) {
        self.hue = hue
        self.saturation = saturation
        self.brightness = brightness
    }

    public var family: ColorFamily {
        ColorFamily(hue: hue, saturation: saturation, brightness: brightness)
    }

    /// Orders colours so that similar ones end up side by side: by family,
    /// then by hue (colours) or brightness (greys).
    public static func sortsBefore(_ a: PieceColor, _ b: PieceColor) -> Bool {
        let fa = a.family, fb = b.family
        if fa != fb { return fa < fb }
        if fa.isChromatic, a.hue != b.hue { return a.hue < b.hue }
        return a.brightness < b.brightness
    }

    /// Finds the dominant colour of a small bitmap of 8-bit RGBA pixels
    /// (alpha last, not premultiplied or fully opaque).
    public static func dominant(rgba bytes: [UInt8]) -> PieceColor {
        struct Tally { var count = 0; var x = 0.0; var y = 0.0; var s = 0.0; var v = 0.0 }
        var tallies = [Tally](repeating: Tally(), count: ColorFamily.allCases.count)
        var index = 0
        while index + 3 < bytes.count {
            defer { index += 4 }
            guard bytes[index + 3] > 127 else { continue }
            let (h, s, v) = hsv(red: Double(bytes[index]) / 255,
                                green: Double(bytes[index + 1]) / 255,
                                blue: Double(bytes[index + 2]) / 255)
            let family = ColorFamily(hue: h, saturation: s, brightness: v)
            // Hue is an angle: average it as a vector so red at 0.98 and 0.02 agree.
            tallies[family.rawValue].count += 1
            tallies[family.rawValue].x += cos(h * 2 * .pi)
            tallies[family.rawValue].y += sin(h * 2 * .pi)
            tallies[family.rawValue].s += s
            tallies[family.rawValue].v += v
        }
        guard let best = tallies.indices.max(by: { tallies[$0].count < tallies[$1].count }),
              tallies[best].count > 0 else {
            return PieceColor(hue: 0, saturation: 0, brightness: 0.5)
        }
        let tally = tallies[best]
        let n = Double(tally.count)
        var hue = atan2(tally.y, tally.x) / (2 * .pi)
        if hue < 0 { hue += 1 }
        var color = PieceColor(hue: hue, saturation: tally.s / n, brightness: tally.v / n)
        // Averaging can drift across a family boundary; keep the winning family.
        if color.family != ColorFamily(rawValue: best) {
            color = representative(of: ColorFamily(rawValue: best)!, brightness: color.brightness)
        }
        return color
    }

    private static func representative(of family: ColorFamily, brightness: Double) -> PieceColor {
        switch family {
        case .white: return PieceColor(hue: 0, saturation: 0, brightness: 0.9)
        case .gray: return PieceColor(hue: 0, saturation: 0, brightness: min(max(brightness, 0.3), 0.7))
        case .black: return PieceColor(hue: 0, saturation: 0, brightness: 0.1)
        default:
            let hues: [ColorFamily: Double] = [.red: 0, .orange: 27, .yellow: 55, .green: 115, .teal: 180,
                                               .blue: 225, .purple: 272, .pink: 318]
            return PieceColor(hue: (hues[family] ?? 0) / 360, saturation: 0.6, brightness: max(brightness, 0.5))
        }
    }

    /// Standard RGB → HSV, everything in 0...1.
    public static func hsv(red r: Double, green g: Double, blue b: Double) -> (Double, Double, Double) {
        let maxValue = max(r, g, b), minValue = min(r, g, b)
        let delta = maxValue - minValue
        var hue = 0.0
        if delta > 0 {
            if maxValue == r {
                hue = ((g - b) / delta).truncatingRemainder(dividingBy: 6)
            } else if maxValue == g {
                hue = (b - r) / delta + 2
            } else {
                hue = (r - g) / delta + 4
            }
            hue /= 6
            if hue < 0 { hue += 1 }
        }
        let saturation = maxValue > 0 ? delta / maxValue : 0
        return (hue, saturation, maxValue)
    }
}
