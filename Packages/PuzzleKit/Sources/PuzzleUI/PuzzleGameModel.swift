import CoreGraphics
import Observation
#if os(macOS)
import AppKit
#endif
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

    /// Main colour of each piece, for sorting by colour.
    public private(set) var pieceColors: [PieceColor] = []
    /// Loose pieces that don't match are dimmed and can't be picked up.
    public var filter: PieceFilter = .all
    /// Groups selected to be moved or tidied together.
    public private(set) var selection: Set<Int> = []
    /// When on, dragging on the empty table draws a selection rectangle and
    /// a tap adds or removes a piece from the selection (for iPad; on Mac,
    /// holding Shift does the same).
    public var isSelecting = false
    /// The selection rectangle being drawn, in screen coordinates.
    public private(set) var selectionRectangle: CGRect?
    /// The table as it was before the last tidy-up, until a piece is moved.
    public private(set) var stateBeforeArranging: PuzzleState?
    /// The tray last clicked by its title: the one to rename or remove.
    public private(set) var selectedTrayID: Int?
    /// Shows the rename field for the selected tray.
    public var isRenamingTray = false

    /// Size of the board view, kept up to date by the view.
    var viewSize: CGSize = .zero
    /// Where the pointer hovers on Mac (screen coordinates), if it is over the board.
    @ObservationIgnored var hoverLocation: CGPoint?
    private var sourceImage: CGImage?
    private var draggedGroups: [Int] = []
    /// The tray being moved by its title strip, if any.
    private var draggedTray: Int?
    private var selectionStart: CGPoint?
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
        let (picture, state, images, colors) = await Task.detached(priority: .userInitiated) {
            let picture = current ?? SourceImage.sample()
            let ratio = Double(picture.width) / Double(picture.height)
            let grid = PuzzleCut.gridDimensions(approximatePieceCount: count, aspectRatio: ratio)
            let pieceSize = CGSize(width: CGFloat(picture.width) / CGFloat(grid.columns),
                                   height: CGFloat(picture.height) / CGFloat(grid.rows))
            let cut = PuzzleCut.random(rows: grid.rows, columns: grid.columns, pieceSize: pieceSize, seed: seed)
            let state = PuzzleState(cut: cut, allowsRotation: rotation,
                                    scatterIn: PuzzleState.defaultTable(for: cut),
                                    keepingFree: PuzzleState.assemblyArea(for: cut), seed: seed &+ 1)
            let images = PieceRenderer.renderPieces(of: picture, cut: cut)
            let colors = PieceRenderer.dominantColors(of: picture, cut: cut)
            return (picture, state, images, colors)
        }.value

        sourceImage = picture
        referenceImage = Image(decorative: picture, scale: 1)
        referenceAspectRatio = CGFloat(picture.width) / CGFloat(max(picture.height, 1))
        pieceImages = images.map { Image(decorative: $0, scale: 1) }
        pieceColors = colors
        self.state = state
        draggedGroups = []
        draggedTray = nil
        selectedTrayID = nil
        selectedGroup = nil
        selection = []
        selectionRectangle = nil
        selectionStart = nil
        stateBeforeArranging = nil
        fitToTable()
    }

    // MARK: Camera

    public func fitToTable() {
        guard let state else { return }
        camera = Camera.fitting(state.contentBounds.insetBy(
            dx: -state.cut.knobMargin, dy: -state.cut.knobMargin), in: viewSize)
    }

    public func zoom(by factor: CGFloat) {
        camera = camera.zoomed(by: factor, around: CGPoint(x: viewSize.width / 2, y: viewSize.height / 2))
    }

    // MARK: Gestures (screen coordinates)

    /// The group under a screen point, skipping pieces hidden by the filter.
    func groupID(atScreen screenPoint: CGPoint) -> Int? {
        guard let state else { return nil }
        let cut = state.cut, filter = filter
        return state.groupID(at: camera.toBoard(screenPoint)) { filter.includes($0, in: cut) }
    }

    /// Whether a drag starting on empty table should draw a selection
    /// rectangle instead of moving the view.
    var selectsInsteadOfPanning: Bool { isSelecting || Self.isShiftDown }

    /// Picks up the group under the finger, with the rest of the selection
    /// if it is selected. Returns false on empty table, so the gesture can
    /// pan or select instead.
    func beginDrag(at screenPoint: CGPoint) -> Bool {
        guard var state else { return false }
        guard let id = groupID(atScreen: screenPoint) else {
            // Grabbing a tray by its title carries its pieces along.
            guard let trayID = trayID(atScreen: screenPoint) else { return false }
            draggedTray = trayID
            draggedGroups = state.looseGroupIDs(inTray: trayID)
            state.bringTrayToFront(trayID)
            state.bringToFront(Set(draggedGroups))
            self.state = state
            selectedTrayID = trayID
            stateBeforeArranging = nil
            return true
        }
        if selection.contains(id) {
            draggedGroups = state.zOrder.filter { selection.contains($0) }
            state.bringToFront(selection)
        } else {
            draggedGroups = [id]
            state.bringToFront(id)
        }
        self.state = state
        selectedGroup = id
        stateBeforeArranging = nil
        return true
    }

    func drag(by screenDelta: CGSize) {
        guard !draggedGroups.isEmpty, var state else { return }
        let delta = CGPoint(x: screenDelta.width, y: screenDelta.height) * (1 / camera.scale)
        for id in draggedGroups { state.moveGroup(id, by: delta) }
        if let draggedTray { state.moveTray(draggedTray, by: delta) }
        self.state = state
    }

    func endDrag() {
        let ids = draggedGroups
        draggedGroups = []
        if draggedTray != nil {
            draggedTray = nil
            return
        }
        for id in ids where state?.groups[id] != nil {
            // Let go over a tray: it slides into a free place there.
            if state?.dropIntoTray(id) != true { snap(id) }
        }
        pruneSelection()
    }

    // MARK: Selection

    func beginSelection(at screenPoint: CGPoint) {
        selectionStart = screenPoint
        selectionRectangle = CGRect(origin: screenPoint, size: .zero)
    }

    func updateSelection(to screenPoint: CGPoint) {
        guard let start = selectionStart else { return }
        selectionRectangle = CGRect(x: min(start.x, screenPoint.x), y: min(start.y, screenPoint.y),
                                    width: abs(screenPoint.x - start.x), height: abs(screenPoint.y - start.y))
    }

    /// Selects what is inside the rectangle, adding to the current selection.
    func endSelection() {
        defer {
            selectionStart = nil
            selectionRectangle = nil
        }
        guard let rectangle = selectionRectangle, let state else { return }
        let topLeft = camera.toBoard(CGPoint(x: rectangle.minX, y: rectangle.minY))
        let bottomRight = camera.toBoard(CGPoint(x: rectangle.maxX, y: rectangle.maxY))
        let board = CGRect(x: topLeft.x, y: topLeft.y, width: bottomRight.x - topLeft.x, height: bottomRight.y - topLeft.y)
        let cut = state.cut, filter = filter
        for id in state.groupIDs(in: board) {
            if let group = state.groups[id], filter.includes(group, in: cut) { selection.insert(id) }
        }
    }

    /// Click or tap: turns a piece, or adds/removes it from the selection
    /// in selection mode (or with Shift). A tap on the empty table clears
    /// the selection.
    func tap(at screenPoint: CGPoint) {
        guard let id = groupID(atScreen: screenPoint) else {
            selectedTrayID = trayID(atScreen: screenPoint)
            if !isSelecting, selectedTrayID == nil { clearSelection() }
            return
        }
        if selectsInsteadOfPanning {
            if selection.contains(id) { selection.remove(id) } else { selection.insert(id) }
        } else {
            rotate(id, clockwise: true)
        }
    }

    public var hasSelection: Bool { !selection.isEmpty }

    public func clearSelection() {
        selection = []
    }

    /// Selects every loose piece the filter shows.
    public func selectAllLoosePieces() {
        guard let state else { return }
        let cut = state.cut, filter = filter
        selection = Set(state.groups.values
            .filter { $0.pieces.count == 1 && filter.includes($0, in: cut) }
            .map(\.id))
    }

    private func pruneSelection() {
        guard let groups = state?.groups else { return }
        selection = selection.filter { groups[$0] != nil }
    }

    private static var isShiftDown: Bool {
        #if os(macOS)
        return NSEvent.modifierFlags.contains(.shift)
        #else
        return false
        #endif
    }

    // MARK: Tidying up

    /// Lays every loose piece out in labelled trays under the table.
    public func arrange(_ mode: SortMode) {
        guard var state else { return }
        let before = state
        state.arrangeLoosePieces(mode, colors: pieceColors)
        self.state = state
        stateBeforeArranging = before
        fitToTable()
    }

    /// Lines the selected loose pieces up in neat rows where they are.
    public func arrangeSelection() {
        guard var state, !selection.isEmpty else { return }
        let before = state
        state.arrangeGroups(state.zOrder.filter { selection.contains($0) })
        self.state = state
        stateBeforeArranging = before
    }

    /// Puts the pieces back where they were before the last tidy-up.
    public func undoArrange() {
        guard let before = stateBeforeArranging else { return }
        state = before
        stateBeforeArranging = nil
        pruneSelection()
    }

    public func removeTrays() {
        state?.removeTrays()
        selectedTrayID = nil
    }

    // MARK: Trays made by hand

    /// The tray whose title strip is under a screen point.
    func trayID(atScreen screenPoint: CGPoint) -> Int? {
        // At least 28 points tall on screen, whatever the zoom.
        state?.trayID(headerAt: camera.toBoard(screenPoint), minimumHeaderHeight: 28 / camera.scale)
    }

    public var selectedTray: PieceTray? {
        guard let selectedTrayID else { return nil }
        return state?.trays.first { $0.id == selectedTrayID }
    }

    /// Adds an empty tray, ready to receive pieces, in the free spot nearest
    /// to the middle of the view (never on top of pieces or another tray).
    /// If that spot is off screen, the view moves to show it.
    public func addTray() {
        guard var state else { return }
        let center = camera.toBoard(CGPoint(x: viewSize.width / 2, y: viewSize.height / 2))
        let number = state.trays.filter(\.isManual).count + 1
        let id = state.addTray(title: "Bac \(number)", near: center)
        self.state = state
        selectedTrayID = id
        guard let tray = state.trays.first(where: { $0.id == id }) else { return }
        let topLeft = camera.toScreen(tray.origin)
        let bottomRight = camera.toScreen(CGPoint(x: tray.frame.maxX, y: tray.frame.maxY))
        let onScreen = CGRect(origin: .zero, size: viewSize)
        if !onScreen.contains(topLeft) || !onScreen.contains(bottomRight) {
            let shift = CGPoint(x: viewSize.width / 2, y: viewSize.height / 2)
                - camera.toScreen(CGPoint(x: tray.frame.midX, y: tray.frame.midY))
            camera.offset = camera.offset + shift
        }
    }

    public func renameSelectedTray(to title: String) {
        guard let selectedTrayID else { return }
        state?.renameTray(selectedTrayID, to: title)
    }

    /// Removes the selected tray; its pieces stay where they are.
    public func removeSelectedTray() {
        guard let selectedTrayID else { return }
        state?.removeTray(selectedTrayID)
        self.selectedTrayID = nil
    }

    func pan(by screenDelta: CGSize) {
        camera.offset = camera.offset + CGPoint(x: screenDelta.width, y: screenDelta.height)
    }

    /// Whether pieces of the current puzzle can be turned.
    public var canRotate: Bool { state?.allowsRotation ?? false }

    /// Click or tap on a piece: a quarter turn clockwise.
    func rotateGroup(at screenPoint: CGPoint, clockwise: Bool = true) {
        guard let id = groupID(atScreen: screenPoint) else { return }
        rotate(id, clockwise: clockwise)
    }

    /// Keyboard and toolbar: turns the piece under the pointer, or else the
    /// piece handled last.
    public func rotateCurrentPiece(clockwise: Bool = true) {
        if let hoverLocation, let id = groupID(atScreen: hoverLocation) {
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
        stateBeforeArranging = nil
        snap(id)
        pruneSelection()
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
