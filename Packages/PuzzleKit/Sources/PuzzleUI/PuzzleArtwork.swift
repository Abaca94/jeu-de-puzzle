import CoreGraphics
import Foundation
import PuzzleCore

/// The pictures that come with the app. All drawn by code (no files to
/// ship, no licences), and all hard on purpose: large areas of similar
/// colour, repeated shapes, few landmarks.
public enum PuzzleArtwork: String, CaseIterable, Identifiable, Sendable {
    case nebula, sky, sea, forest, mosaic, confetti, gradient

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .nebula: return "Nébuleuse"
        case .sky: return "Ciel nuageux"
        case .sea: return "Pleine mer"
        case .forest: return "Forêt de sapins"
        case .mosaic: return "Mosaïque"
        case .confetti: return "Confettis"
        case .gradient: return "Dégradé"
        }
    }

    /// How hard it is, from 1 to 5, shown as stars.
    public var difficulty: Int {
        switch self {
        case .nebula, .forest, .confetti: return 3
        case .sky, .sea, .mosaic: return 4
        case .gradient: return 5
        }
    }

    /// Draws the picture. Same size and seed, same picture.
    public func image(width: Int = 2400, height: Int = 1600, seed: UInt64 = 2026) -> CGImage {
        if self == .nebula { return SourceImage.sample(width: width, height: height, seed: seed) }
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        var generator = SeededGenerator(seed: seed &+ UInt64(rawValue.count) &* 7919)
        let canvas = ArtCanvas(context: context, space: space,
                            width: CGFloat(width), height: CGFloat(height))
        switch self {
        case .nebula: break
        case .sky: canvas.drawSky(using: &generator)
        case .sea: canvas.drawSea(using: &generator)
        case .forest: canvas.drawForest(using: &generator)
        case .mosaic: canvas.drawMosaic(using: &generator)
        case .confetti: canvas.drawConfetti(using: &generator)
        case .gradient: canvas.drawGradient(using: &generator)
        }
        return context.makeImage()!
    }
}

/// Drawing helpers. CoreGraphics is y-up here: y = 0 is the bottom of the picture.
private struct ArtCanvas {
    let context: CGContext
    let space: CGColorSpace
    let width: CGFloat
    let height: CGFloat

    /// Sizes are given for a 2400-pixel-wide picture and scaled from there,
    /// so thumbnails look like the real thing.
    var unit: CGFloat { width / 2400 }

    func color(_ hue: Double, _ saturation: Double, _ brightness: Double, _ alpha: Double = 1) -> CGColor {
        let (r, g, b) = SourceImage.rgb(hue: hue, saturation: saturation, brightness: brightness)
        return CGColor(colorSpace: space, components: [r, g, b, CGFloat(alpha)])!
    }

    func verticalGradient(_ colors: [CGColor], locations: [CGFloat]) {
        let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: locations)!
        context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: height), options: [])
    }

    func blob(at center: CGPoint, radius: CGFloat, color inner: CGColor, fade outer: CGColor) {
        let gradient = CGGradient(colorsSpace: space, colors: [inner, outer] as CFArray, locations: [0, 1])!
        context.drawRadialGradient(gradient, startCenter: center, startRadius: 0,
                                   endCenter: center, endRadius: radius, options: [])
    }

    func randomPoint<G: RandomNumberGenerator>(using generator: inout G) -> CGPoint {
        CGPoint(x: .random(in: 0...width, using: &generator), y: .random(in: 0...height, using: &generator))
    }

    // MARK: Pictures

    /// Blue sky, white and grey clouds everywhere.
    func drawSky<G: RandomNumberGenerator>(using generator: inout G) {
        verticalGradient([color(0.58, 0.35, 0.95), color(0.6, 0.6, 0.85), color(0.62, 0.75, 0.6)],
                         locations: [0, 0.5, 1])
        for _ in 0..<70 {
            // A cloud is a cluster of soft puffs.
            let center = randomPoint(using: &generator)
            let size = CGFloat.random(in: 80...260, using: &generator) * unit
            let grey = Double.random(in: 0.82...1, using: &generator)
            for _ in 0..<14 {
                let puff = CGPoint(x: center.x + .random(in: -2...2, using: &generator) * size,
                                   y: center.y + .random(in: -0.6...0.6, using: &generator) * size)
                blob(at: puff, radius: size * .random(in: 0.5...1.2, using: &generator),
                     color: color(0.6, 0.04, grey, 0.35), fade: color(0.6, 0.04, grey, 0))
            }
        }
    }

    /// Open sea: blues and greens, thousands of small waves.
    func drawSea<G: RandomNumberGenerator>(using generator: inout G) {
        verticalGradient([color(0.55, 0.9, 0.25), color(0.52, 0.7, 0.55), color(0.56, 0.35, 0.85)],
                         locations: [0, 0.7, 1])
        context.setLineCap(.round)
        for _ in 0..<2200 {
            let start = randomPoint(using: &generator)
            // Waves are smaller and flatter towards the horizon (top).
            let depth = 1 - start.y / height
            let length = CGFloat.random(in: 20...90, using: &generator) * unit * (0.4 + depth)
            let path = CGMutablePath()
            path.move(to: start)
            path.addQuadCurve(to: CGPoint(x: start.x + length, y: start.y),
                              control: CGPoint(x: start.x + length / 2, y: start.y + length * 0.25))
            context.addPath(path)
            let light = Bool.random(using: &generator)
            context.setStrokeColor(light
                ? color(0.5, 0.15, 1, .random(in: 0.15...0.5, using: &generator))
                : color(0.57, 0.9, .random(in: 0.2...0.45, using: &generator), 0.5))
            context.setLineWidth(.random(in: 2...6, using: &generator) * unit * (0.5 + depth))
            context.strokePath()
        }
    }

    /// Rows of fir trees, all green, bigger in front.
    func drawForest<G: RandomNumberGenerator>(using generator: inout G) {
        verticalGradient([color(0.3, 0.5, 0.25), color(0.33, 0.35, 0.5), color(0.55, 0.2, 0.85)],
                         locations: [0, 0.6, 1])
        // From the back (top) to the front (bottom), so front trees cover back ones.
        let rows = 9
        for row in 0..<rows {
            let depth = CGFloat(row) / CGFloat(rows - 1)
            let baseY = height * (0.62 - 0.7 * depth)
            let treeHeight = (120 + 420 * depth) * unit
            let count = Int(60 - 40 * depth)
            for _ in 0..<count {
                let x = CGFloat.random(in: -0.05...1.05, using: &generator) * width
                let y = baseY + .random(in: -40...40, using: &generator) * unit
                let h = treeHeight * .random(in: 0.7...1.2, using: &generator)
                let w = h * .random(in: 0.35...0.5, using: &generator)
                let hue = Double.random(in: 0.25...0.4, using: &generator)
                let shade = Double(0.2 + 0.45 * (1 - depth)) * .random(in: 0.7...1.1, using: &generator)
                context.setFillColor(color(0.08, 0.5, Double(0.25 * (1 - depth) + 0.1)))
                context.fill(CGRect(x: x - w * 0.05, y: y - h * 0.12, width: w * 0.1, height: h * 0.15))
                let tree = CGMutablePath()
                for tier in 0..<3 {
                    let bottom = y + h * CGFloat(tier) * 0.25
                    let tierWidth = w * (1 - CGFloat(tier) * 0.25)
                    tree.move(to: CGPoint(x: x - tierWidth / 2, y: bottom))
                    tree.addLine(to: CGPoint(x: x + tierWidth / 2, y: bottom))
                    tree.addLine(to: CGPoint(x: x, y: bottom + h * 0.5))
                    tree.closeSubpath()
                }
                context.addPath(tree)
                context.setFillColor(color(hue, 0.6, min(shade, 0.8)))
                context.fillPath()
            }
        }
    }

    /// Small tiles in a narrow range of colours.
    func drawMosaic<G: RandomNumberGenerator>(using generator: inout G) {
        let baseHue = Double.random(in: 0..<1, using: &generator)
        let tile = 34 * unit
        let columns = Int((width / tile).rounded(.up)), rows = Int((height / tile).rounded(.up))
        context.setFillColor(color(baseHue, 0.3, 0.15))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        for row in 0..<rows {
            for column in 0..<columns {
                let hue = baseHue + .random(in: -0.08...0.08, using: &generator)
                // A slow wave of brightness across the picture, plus noise.
                let wave = 0.5 + 0.2 * sin(Double(column) * 0.15) * cos(Double(row) * 0.2)
                context.setFillColor(color(hue, .random(in: 0.4...0.8, using: &generator),
                                           wave + .random(in: -0.15...0.25, using: &generator)))
                let inset = tile * 0.08
                context.fill(CGRect(x: CGFloat(column) * tile + inset, y: CGFloat(row) * tile + inset,
                                    width: tile - 2 * inset, height: tile - 2 * inset))
            }
        }
    }

    /// Thousands of bright paper bits on white.
    func drawConfetti<G: RandomNumberGenerator>(using generator: inout G) {
        context.setFillColor(color(0, 0, 0.97))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let palette: [Double] = [0, 0.08, 0.14, 0.33, 0.55, 0.62, 0.8, 0.9]
        for _ in 0..<5000 {
            let center = randomPoint(using: &generator)
            let size = CGSize(width: .random(in: 10...28, using: &generator) * unit,
                              height: .random(in: 5...12, using: &generator) * unit)
            context.saveGState()
            context.translateBy(x: center.x, y: center.y)
            context.rotate(by: .random(in: 0..<(.pi), using: &generator))
            context.setFillColor(color(palette.randomElement(using: &generator)!,
                                       .random(in: 0.6...0.95, using: &generator),
                                       .random(in: 0.75...1, using: &generator)))
            context.fill(CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height))
            context.restoreGState()
        }
    }

    /// Only colour: a smooth blend between four corners. The hardest.
    func drawGradient<G: RandomNumberGenerator>(using generator: inout G) {
        let hue = Double.random(in: 0..<1, using: &generator)
        let gradient = CGGradient(colorsSpace: space, colors: [
            color(hue, 0.8, 0.9), color(hue + 0.25, 0.7, 0.75), color(hue + 0.5, 0.6, 0.55),
        ] as CFArray, locations: [0, 0.5, 1])!
        context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: width, y: height), options: [])
        // A second, crossing blend so no two places have the same colour.
        let cross = CGGradient(colorsSpace: space, colors: [
            color(hue + 0.75, 0.6, 1, 0.45), color(hue + 0.75, 0.6, 1, 0),
        ] as CFArray, locations: [0, 1])!
        context.drawLinearGradient(cross, start: CGPoint(x: 0, y: height), end: CGPoint(x: width, y: 0), options: [])
        // Fine grain, like printed cardboard.
        for _ in 0..<6000 {
            let point = randomPoint(using: &generator)
            context.setFillColor(color(0, 0, Double.random(in: 0...1, using: &generator), 0.06))
            context.fill(CGRect(x: point.x, y: point.y, width: 3 * unit, height: 3 * unit))
        }
    }
}
