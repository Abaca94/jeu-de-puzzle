import CoreGraphics
import Observation
import PuzzleCore
import SwiftUI

/// Drives one game: builds a puzzle from an image, and turns gestures on the
/// board into moves on `PuzzleState`.
@MainActor
@Observable
public final class PuzzleGameModel {
    public static let pieceCountChoices = [100, 300, 500, 1000, 1500, 2000]

    /// Settings for the next puzzle.
    public var pieceCount = 500
    /// On by default: pieces start turned at random, which is what makes a
    /// big puzzle hard.
    public var allowsRotation = true

    public private(set) var state: PuzzleState?
    public private(set) var pieceImages: [Image] = []
    /// The whole picture, like the lid of the box, to look at while solving.
    public private(set) var referenceImage: Image?
    /// Width / height of the picture, for laying out the reference.
    public private(set) var referenceAspectRatio: CGFloat = 1
    public private(set) var isPreparing = false
    /// Goes up each time pieces snap together (drives haptics and sounds).
    public private(set) var snapCount = 0
    public var camera = Camera()

    /// Size of the board view, kept up to date by the view.
    var viewSize: CGSize = .zero
    /// Where the pointer hovers on Mac (screen coordinates), if it is over the board.
    @ObservationIgnored var hoverLocation: CGPoint?
    private var sourceImage: CGImage?
    private var draggedGroup: Int?
    /// The group picked up or turned last: the keyboard shortcut and toolbar
    /// button turn it when the pointer isn't over a piece.
    @ObservationIgnored private var selectedGroup: Int?

    public init() {}

    // MARK: New game

    /// Cuts `image` (or the current picture, or the built-in sample) into a
    /// new puzzle with the current settings.
    public func newGame(with image: CGImage? = nil) async {
        guard !isPreparing else { return }
        isPreparing = true
        defer { isPreparing = false }

        let count = pieceCount
        let rotation = allowsRotation
        let seed = UInt64.random(in: .min ... .max)
        let current = image ?? sourceImage
        let (picture, state, images) = await Task.detached(priority: .userInitiated) {
            let picture = current ?? SourceImage.sample()
            let ratio = Double(picture.width) / Double(picture.height)
            let grid = PuzzleCut.gridDimensions(approximatePieceCount: count, aspectRatio: ratio)
            let pieceSize = CGSize(width: CGFloat(picture.width) / CGFloat(grid.columns),
                                   height: CGFloat(picture.height) / CGFloat(grid.rows))
            let cut = PuzzleCut.random(rows: grid.rows, columns: grid.columns, pieceSize: pieceSize, seed: seed)
            let state = PuzzleState(cut: cut, allowsRotation: rotation,
                                    scatterIn: PuzzleState.defaultTable(for: cut), seed: seed &+ 1)
            let images = PieceRenderer.renderPieces(of: picture, cut: cut)
            return (picture, state, images)
        }.value

        sourceImage = picture
        referenceImage = Image(decorative: picture, scale: 1)
        referenceAspectRatio = CGFloat(picture.width) / CGFloat(max(picture.height, 1))
        pieceImages = images.map { Image(decorative: $0, scale: 1) }
        self.state = state
        draggedGroup = nil
        selectedGroup = nil
        fitToTable()
    }

    // MARK: Camera

    public func fitToTable() {
        guard let state else { return }
        camera = Camera.fitting(PuzzleState.defaultTable(for: state.cut).insetBy(
            dx: -state.cut.knobMargin, dy: -state.cut.knobMargin), in: viewSize)
    }

    public func zoom(by factor: CGFloat) {
        camera = camera.zoomed(by: factor, around: CGPoint(x: viewSize.width / 2, y: viewSize.height / 2))
    }

    // MARK: Gestures (screen coordinates)

    /// Picks up the group under the finger. Returns false on empty table,
    /// so the gesture can pan instead.
    func beginDrag(at screenPoint: CGPoint) -> Bool {
        guard var state, let id = state.groupID(at: camera.toBoard(screenPoint)) else { return false }
        state.bringToFront(id)
        self.state = state
        draggedGroup = id
        selectedGroup = id
        return true
    }

    func drag(by screenDelta: CGSize) {
        guard let id = draggedGroup else { return }
        state?.moveGroup(id, by: CGPoint(x: screenDelta.width, y: screenDelta.height) * (1 / camera.scale))
    }

    func endDrag() {
        guard let id = draggedGroup else { return }
        draggedGroup = nil
        snap(id)
    }

    func pan(by screenDelta: CGSize) {
        camera.offset = camera.offset + CGPoint(x: screenDelta.width, y: screenDelta.height)
    }

    /// Whether pieces of the current puzzle can be turned.
    public var canRotate: Bool { state?.allowsRotation ?? false }

    /// Click or tap on a piece: a quarter turn clockwise.
    func rotateGroup(at screenPoint: CGPoint, clockwise: Bool = true) {
        guard let state, let id = state.groupID(at: camera.toBoard(screenPoint)) else { return }
        rotate(id, clockwise: clockwise)
    }

    /// Keyboard and toolbar: turns the piece under the pointer, or else the
    /// piece handled last.
    public func rotateCurrentPiece(clockwise: Bool = true) {
        if let hoverLocation, let state, let id = state.groupID(at: camera.toBoard(hoverLocation)) {
            rotate(id, clockwise: clockwise)
        } else if let selectedGroup, state?.groups[selectedGroup] != nil {
            rotate(selectedGroup, clockwise: clockwise)
        }
    }

    private func rotate(_ id: Int, clockwise: Bool) {
        guard var state, state.allowsRotation else { return }
        state.bringToFront(id)
        state.rotateGroup(id, clockwise: clockwise)
        self.state = state
        selectedGroup = id
        snap(id)
    }

    private func snap(_ id: Int) {
        guard let state else { return }
        // A quarter of a piece: forgiving, but only real neighbours qualify.
        let tolerance = min(state.cut.pieceSize.width, state.cut.pieceSize.height) * 0.25
        if self.state?.snapGroup(id, tolerance: tolerance) ?? 0 > 0 {
            selectedGroup = id
            snapCount += 1
        }
    }
}
