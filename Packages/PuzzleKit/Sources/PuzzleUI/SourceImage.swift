import CoreGraphics
import Foundation
import ImageIO
import PuzzleCore
import UniformTypeIdentifiers

public enum SourceImage {
    /// Loads a picture from disk, applying its orientation and capping its
    /// size so very large photos stay fast to cut.
    public static func load(from url: URL, maxPixelSize: Int = 4096) -> CGImage? {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// Decodes a picture from memory (for example from the Photos library),
    /// with the same orientation fix and size cap as `load(from:)`.
    public static func load(data: Data, maxPixelSize: Int = 4096) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// The picture as JPEG, to save it with the game. Quality 0.9 keeps the
    /// fine detail that hard puzzles rely on.
    public static func jpegData(of image: CGImage, quality: Double = 0.9) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            data as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image,
                                   [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }

    /// A small JPEG copy for the list of saved games.
    public static func thumbnailData(fromJPEG full: Data, maxPixelSize: Int = 360) -> Data? {
        guard let small = load(data: full, maxPixelSize: maxPixelSize) else { return nil }
        return jpegData(of: small, quality: 0.8)
    }

    /// Decodes a saved picture at its full size (no cap: the pieces of a
    /// saved game were cut from exactly this size).
    public static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    }

    /// A built-in abstract picture full of soft gradients and overlapping
    /// shapes: few distinctive landmarks, so it makes a hard puzzle.
    public static func sample(width: Int = 2400, height: Int = 1600, seed: UInt64 = 2026) -> CGImage {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        var generator = SeededGenerator(seed: seed)
        let w = CGFloat(width), h = CGFloat(height)

        func color(hue: Double, saturation: Double = 0.7, brightness: Double = 0.9, alpha: Double = 1) -> CGColor {
            let (r, g, b) = rgb(hue: hue, saturation: saturation, brightness: brightness)
            return CGColor(colorSpace: space, components: [r, g, b, CGFloat(alpha)])!
        }

        let baseHue = Double.random(in: 0..<1, using: &generator)
        let background = CGGradient(colorsSpace: space, colors: [
            color(hue: baseHue, brightness: 0.35),
            color(hue: baseHue + 0.15, saturation: 0.5, brightness: 0.85),
            color(hue: baseHue + 0.4, brightness: 0.55),
        ] as CFArray, locations: [0, 0.55, 1])!
        context.drawLinearGradient(background, start: .zero, end: CGPoint(x: w, y: h), options: [])

        for _ in 0..<420 {
            // Scaled to the picture, so small previews work too.
            let radius = CGFloat.random(in: 20...max(21, min(w, h) * 0.18), using: &generator) * min(1, min(w, h) / 400)
            let center = CGPoint(x: .random(in: 0...w, using: &generator), y: .random(in: 0...h, using: &generator))
            let hue = baseHue + Double.random(in: -0.25...0.45, using: &generator)
            let inner = color(hue: hue, saturation: .random(in: 0.3...0.9, using: &generator),
                              brightness: .random(in: 0.4...1, using: &generator), alpha: 0.55)
            let outer = color(hue: hue + 0.08, alpha: 0)
            let glow = CGGradient(colorsSpace: space, colors: [inner, outer] as CFArray, locations: [0, 1])!
            context.drawRadialGradient(glow, startCenter: center, startRadius: 0,
                                       endCenter: center, endRadius: radius, options: [])
        }

        context.setLineCap(.round)
        for _ in 0..<60 {
            let path = CGMutablePath()
            path.move(to: CGPoint(x: .random(in: 0...w, using: &generator), y: .random(in: 0...h, using: &generator)))
            path.addCurve(
                to: CGPoint(x: .random(in: 0...w, using: &generator), y: .random(in: 0...h, using: &generator)),
                control1: CGPoint(x: .random(in: 0...w, using: &generator), y: .random(in: 0...h, using: &generator)),
                control2: CGPoint(x: .random(in: 0...w, using: &generator), y: .random(in: 0...h, using: &generator))
            )
            context.addPath(path)
            context.setStrokeColor(color(hue: baseHue + .random(in: 0...0.5, using: &generator),
                                         saturation: 0.4, brightness: 1, alpha: 0.18))
            context.setLineWidth(.random(in: 2...14, using: &generator))
            context.strokePath()
        }
        return context.makeImage()!
    }

    static func rgb(hue: Double, saturation s: Double, brightness v: Double) -> (CGFloat, CGFloat, CGFloat) {
        let h = (hue.truncatingRemainder(dividingBy: 1) + 1).truncatingRemainder(dividingBy: 1) * 6
        let c = v * s
        let x = c * (1 - abs(h.truncatingRemainder(dividingBy: 2) - 1))
        let m = v - c
        let (r, g, b): (Double, Double, Double)
        switch Int(h) {
        case 0: (r, g, b) = (c, x, 0)
        case 1: (r, g, b) = (x, c, 0)
        case 2: (r, g, b) = (0, c, x)
        case 3: (r, g, b) = (0, x, c)
        case 4: (r, g, b) = (x, 0, c)
        default: (r, g, b) = (c, 0, x)
        }
        return (CGFloat(r + m), CGFloat(g + m), CGFloat(b + m))
    }
}
