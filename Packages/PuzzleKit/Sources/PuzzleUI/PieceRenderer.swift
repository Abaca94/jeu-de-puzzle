import CoreGraphics
import Foundation
import PuzzleCore

/// Cuts the source image into one bitmap per piece (knobs included), once,
/// so the board only has to place ready-made images.
public enum PieceRenderer {
    /// Renders every piece. The image must be `cut.imageSize` pixels; each
    /// returned bitmap covers the piece body plus `cut.knobMargin` on every side.
    /// `pixelsPerPiece` caps the resolution of a piece body to keep memory
    /// reasonable on 2000-piece puzzles.
    public static func renderPieces(of image: CGImage, cut: PuzzleCut,
                                    pixelsPerPiece: CGFloat? = nil) -> [CGImage] {
        let pixelsPerPiece = pixelsPerPiece ?? suggestedResolution(for: cut)
        let count = cut.pieceCount
        var results = [CGImage?](repeating: nil, count: count)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: count) { piece in
            let rendered = render(piece: piece, of: image, cut: cut, pixelsPerPiece: pixelsPerPiece)
            lock.lock()
            results[piece] = rendered
            lock.unlock()
        }
        return results.map { $0 ?? emptyImage }
    }

    /// Piece resolution that keeps all bitmaps within ~256 MB: sharp for a
    /// few hundred pieces, lighter for 2000.
    public static func suggestedResolution(for cut: PuzzleCut, memoryBudget: Double = 256_000_000) -> CGFloat {
        let sizeFactor = 1 + 2 * Double(EdgeShape.maximumReach)
        let perPiece = (memoryBudget / Double(4 * max(cut.pieceCount, 1))).squareRoot() / sizeFactor
        return CGFloat(min(160, max(48, perPiece)))
    }

    static func render(piece: Int, of image: CGImage, cut: PuzzleCut, pixelsPerPiece: CGFloat) -> CGImage? {
        let w = cut.pieceSize.width, h = cut.pieceSize.height
        let margin = cut.knobMargin
        let scale = pixelsPerPiece / max(w, h)
        let width = Int(((w + 2 * margin) * scale).rounded(.up))
        let height = Int(((h + 2 * margin) * scale).rounded(.up))
        guard width > 0, height > 0,
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }

        context.interpolationQuality = .high
        // y-down, units = image pixels, piece body at (0, 0).
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: scale, y: -scale)
        context.translateBy(x: margin, y: margin)

        let home = cut.homeRect(of: piece)
        let outline = JigsawPath.path(for: piece, in: cut)

        context.saveGState()
        context.addPath(outline)
        context.clip()

        // Only the part of the image under this piece.
        let wanted = home.insetBy(dx: -margin, dy: -margin).integral
        let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        let crop = wanted.intersection(bounds)
        if !crop.isNull, let part = image.cropping(to: crop) {
            let rect = CGRect(x: crop.minX - home.minX, y: crop.minY - home.minY,
                              width: crop.width, height: crop.height)
            // CGContext draws images bottom-up; flip locally so it lands upright.
            context.saveGState()
            context.translateBy(x: 0, y: rect.maxY)
            context.scaleBy(x: 1, y: -1)
            context.draw(part, in: CGRect(x: rect.minX, y: 0, width: rect.width, height: rect.height))
            context.restoreGState()
        }

        // A soft inner rim so edges read well, like a real cardboard cut.
        context.addPath(outline)
        context.setStrokeColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.35))
        context.setLineWidth(3 / scale)
        context.strokePath()
        context.restoreGState()

        context.addPath(outline)
        context.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.25))
        context.setLineWidth(0.75 / scale)
        context.strokePath()

        return context.makeImage()
    }

    /// The main colour of every piece, used to sort pieces by colour.
    public static func dominantColors(of image: CGImage, cut: PuzzleCut) -> [PieceColor] {
        let neutral = PieceColor(hue: 0, saturation: 0, brightness: 0.5)
        var results = [PieceColor](repeating: neutral, count: cut.pieceCount)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: cut.pieceCount) { piece in
            let color = dominantColor(of: piece, in: image, cut: cut) ?? neutral
            lock.lock()
            results[piece] = color
            lock.unlock()
        }
        return results
    }

    /// Shrinks the piece body to a few pixels and looks for its main colour.
    static func dominantColor(of piece: Int, in image: CGImage, cut: PuzzleCut) -> PieceColor? {
        let side = 12
        let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        let crop = cut.homeRect(of: piece).integral.intersection(bounds)
        guard !crop.isNull, !crop.isEmpty, let part = image.cropping(to: crop) else { return nil }
        var bytes = [UInt8](repeating: 0, count: side * side * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: side, height: side,
                                          bitsPerComponent: 8, bytesPerRow: side * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.interpolationQuality = .medium
            context.draw(part, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        return drawn ? PieceColor.dominant(rgba: bytes) : nil
    }

    private static let emptyImage: CGImage = {
        let context = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        return context.makeImage()!
    }()
}
