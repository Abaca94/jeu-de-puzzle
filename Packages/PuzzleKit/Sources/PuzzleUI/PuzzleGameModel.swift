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
    /// The outline of every piece, centred on the piece body like the board
    /// draws it, for the thin line drawn around pieces.
    public private(set) var pieceOutlines: [Path] = []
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
    /// The trays the dragged pieces were picked up from, to tidy on drop.
    private var traysLeft: Set<Int> = []
    private var selectionStart: CGPoint?
    /// The group picked up or turned last: the keyboard shortcut and toolbar
    /// button turn it when the pointer isn't over a piece.
    @ObservationIgnored private var selectedGroup: Int?

    // MARK: Saving state

    /// Where games are saved, found by `startUp()`: iCloud when the app can
    /// use it, else this device.
    public private(set) var store: GameStore?
    /// Saved games, most recently played first.
    public private(set) var savedGames: [GameSummary] = []
    /// The game on the table.
    public private(set) var gameID: UUID?
    public private(set) var gameTitle = ""
    /// The stopwatch. It stops on its own after two minutes without touching
    /// anything, when the app is in the background, and when the puzzle is done.
    public private(set) var clock = GameClock()
    /// Shows the list of saved games.
    public var isShowingSavedGames = false
    /// Opens the file picker for a game sent from the other device as soon
    /// as the list of games appears.
    public var isImportingGame = false
    /// A game that couldn't be opened, to tell the player.
    public var loadError: String?
    /// What the waiting message says while `isPreparing`.
    public private(set) var preparingMessage = "Découpe du puzzle…"

    static let idleDelay: TimeInterval = 120
    static let autosaveDelay: Duration = .seconds(2)

    @ObservationIgnored private var gameCreatedAt = Date()
    @ObservationIgnored private var sourceTitle = "Image abstraite"
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private var idleTask: Task<Void, Never>?
    @ObservationIgnored private var lastActivity = Date()
    /// Pieces moved since the last save.
    @ObservationIgnored private var hasUnsavedMoves = false
    /// Stopwatch time not saved yet.
    @ObservationIgnored private var hasUnsavedTime = false
    /// The save date of the game as we last wrote or read it: a later one
    /// on disk was written by another device.
    @ObservationIgnored private var knownUpdatedAt = Date.distantPast
    @ObservationIgnored private var isAppActive = true
    @ObservationIgnored private var watcher: GameFileWatcher?

    public init() {}

    // MARK: New game

    /// Cuts `image` (or the current picture, or the built-in sample) into a
    /// new puzzle with the current settings.
    public func newGame(with image: CGImage? = nil, title: String? = nil) async {
        guard !isPreparing else { return }
        saveNow()
        preparingMessage = "Découpe du puzzle…"
        isPreparing = true
        defer { isPreparing = false }

        let count = pieceCount
        let rotation = allowsRotation
        let seed = UInt64.random(in: .min ... .max)
        let current = image ?? sourceImage
        let gameTitle = title ?? (image != nil ? "Image" : sourceImage != nil ? sourceTitle : "Image abstraite")
        let id = UUID()
        let createdAt = Date()
        let store = store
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
            // Saved right away with its picture, so it can be resumed.
            if let store, let jpeg = SourceImage.jpegData(of: picture) {
                let game = SavedGame(id: id, title: gameTitle, state: state, elapsed: 0,
                                     createdAt: createdAt, updatedAt: createdAt)
                try? store.create(game, image: jpeg, thumbnail: SourceImage.thumbnailData(fromJPEG: jpeg))
            }
            return (picture, state, images, colors)
        }.value

        sourceTitle = gameTitle
        show(picture: picture, state: state, images: images, colors: colors)
        startGame(id: id, title: gameTitle, createdAt: createdAt, updatedAt: createdAt, elapsed: 0)
        await refreshSavedGames()
    }

    /// Puts a cut puzzle on the table, with nothing selected.
    private func show(picture: CGImage, state: PuzzleState, images: [CGImage], colors: [PieceColor]) {
        sourceImage = picture
        referenceImage = Image(decorative: picture, scale: 1)
        referenceAspectRatio = CGFloat(picture.width) / CGFloat(max(picture.height, 1))
        pieceImages = images.map { Image(decorative: $0, scale: 1) }
        pieceOutlines = Self.outlines(for: state.cut)
        pieceColors = colors
        self.state = state
        draggedGroups = []
        draggedTray = nil
        traysLeft = []
        selectedTrayID = nil
        selectedGroup = nil
        selection = []
        selectionRectangle = nil
        selectionStart = nil
        stateBeforeArranging = nil
        fitToTable()
    }

    /// Piece outlines with the body centred on (0, 0), as the board draws pieces.
    nonisolated static func outlines(for cut: PuzzleCut) -> [Path] {
        let shift = CGAffineTransform(translationX: -cut.pieceSize.width / 2, y: -cut.pieceSize.height / 2)
        return (0..<cut.pieceCount).map { piece in
            Path(JigsawPath.path(for: piece, in: cut)).applying(shift)
        }
    }

    // MARK: Saving and resuming

    /// At launch: finds where games are saved and resumes the last game not
    /// finished, or starts a new one.
    public func startUp() async {
        guard store == nil, !isPreparing else { return }
        preparingMessage = "Ouverture de la dernière partie…"
        isPreparing = true
        let store = await Task.detached(priority: .userInitiated) { GameStore.makeDefault() }.value
        self.store = store
        isPreparing = false
        await refreshSavedGames()
        if let latest = savedGames.first(where: { !$0.isComplete }) {
            await resume(latest.id)
        }
        if state == nil { await newGame() }
    }

    /// Reads the list of saved games again (with iCloud, games from the
    /// other device show up here once downloaded).
    public func refreshSavedGames() async {
        guard let store else { return }
        var games = await Task.detached(priority: .utility) { store.summaries() }.value
        // The game on the table is more up to date than its file.
        if let current = currentSavedGame()?.summary, let index = games.firstIndex(where: { $0.id == current.id }) {
            games[index] = current
        }
        savedGames = games
    }

    /// Puts a saved game back on the table, exactly as it was left.
    public func resume(_ id: UUID) async {
        await resume(id, reloading: false)
    }

    private func resume(_ id: UUID, reloading: Bool) async {
        guard let store, !isPreparing else { return }
        guard reloading || id != gameID else { return }
        if !reloading { saveNow() }
        preparingMessage = reloading ? "Mise à jour depuis l'autre appareil…" : "Reprise de la partie…"
        isPreparing = true
        defer { isPreparing = false }
        let loaded = await Task.detached(priority: .userInitiated) {
            Result { () throws -> (SavedGame, CGImage, [CGImage], [PieceColor]) in
                let game = try store.load(id)
                guard let picture = SourceImage.decode(try store.imageData(for: id)) else {
                    throw GameStoreError.notFound
                }
                let images = PieceRenderer.renderPieces(of: picture, cut: game.state.cut)
                let colors = PieceRenderer.dominantColors(of: picture, cut: game.state.cut)
                return (game, picture, images, colors)
            }
        }.value
        switch loaded {
        case .failure(let error):
            if !reloading { loadError = error.localizedDescription }
        case .success(let (game, picture, images, colors)):
            // Moves made here while loading win over the other device's.
            if reloading, hasUnsavedMoves || gameID != id { return }
            let camera = self.camera
            show(picture: picture, state: game.state, images: images, colors: colors)
            if reloading { self.camera = camera }
            sourceTitle = game.summary.title
            startGame(id: id, title: game.summary.title, createdAt: game.summary.createdAt,
                      updatedAt: game.summary.updatedAt, elapsed: game.summary.elapsed)
        }
    }

    /// Removes a saved game. The game on the table can't be removed.
    public func deleteGame(_ id: UUID) {
        guard let store, id != gameID else { return }
        savedGames.removeAll { $0.id == id }
        Task.detached(priority: .utility) { try? store.delete(id) }
    }

    /// A game to send to the other device; the game on the table is saved
    /// first so it goes with its latest moves.
    public func sharedGame(_ summary: GameSummary) -> SharedGame? {
        guard let store else { return nil }
        let isCurrent = summary.id == gameID
        return SharedGame(id: summary.id, title: summary.title, store: store) { [weak self] in
            guard isCurrent else { return }
            await self?.saveNow(waiting: true, evenIfUnchanged: true)
        }
    }

    /// The game on the table, to send to the other device.
    public var sharedCurrentGame: SharedGame? {
        guard let summary = currentSavedGame()?.summary else { return nil }
        return sharedGame(summary)
    }

    /// Opens a game file sent from the other device (AirDrop, Files). If
    /// this device has the same game, the version played last wins.
    public func importGame(from url: URL) async {
        guard let store, !isPreparing else { return }
        saveNow(waiting: true)
        let imported = await Task.detached(priority: .userInitiated) {
            Result { () throws -> GameSummary in
                let accessing = url.startAccessingSecurityScopedResource()
                defer { if accessing { url.stopAccessingSecurityScopedResource() } }
                return try store.importArchive(Data(contentsOf: url))
            }
        }.value
        switch imported {
        case .failure(let error):
            loadError = error.localizedDescription
        case .success(let summary):
            if summary.id == gameID {
                // Same game as on the table: take it if it is more recent.
                guard summary.updatedAt > knownUpdatedAt else { return }
                hasUnsavedMoves = false
                hasUnsavedTime = false
                await resume(summary.id, reloading: true)
            } else {
                await resume(summary.id)
            }
            await refreshSavedGames()
        }
    }

    private func startGame(id: UUID, title: String, createdAt: Date, updatedAt: Date, elapsed: TimeInterval) {
        saveTask?.cancel()
        saveTask = nil
        gameID = id
        gameTitle = title
        gameCreatedAt = createdAt
        knownUpdatedAt = updatedAt
        hasUnsavedMoves = false
        hasUnsavedTime = false
        stopClock()
        clock = GameClock(elapsed: elapsed)
        noteActivity()
        watchCurrentGame()
    }

    private func currentSavedGame(at now: Date = Date()) -> SavedGame? {
        guard let state, let gameID else { return nil }
        return SavedGame(id: gameID, title: gameTitle, state: state, elapsed: clock.elapsed(at: now),
                         createdAt: gameCreatedAt, updatedAt: now)
    }

    /// Saves the game if anything changed. `waiting` waits until it is on
    /// disk: for when the app is about to be put away.
    public func saveNow(waiting: Bool = false, evenIfUnchanged: Bool = false) {
        saveTask?.cancel()
        saveTask = nil
        guard hasUnsavedMoves || hasUnsavedTime || evenIfUnchanged, let store, let game = currentSavedGame() else { return }
        hasUnsavedMoves = false
        hasUnsavedTime = false
        knownUpdatedAt = game.summary.updatedAt
        if waiting { try? store.save(game) } else { store.saveLater(game) }
        if let index = savedGames.firstIndex(where: { $0.id == game.id }) {
            savedGames[index] = game.summary
        }
    }

    /// After any change to the table: saved a moment later, once the
    /// player pauses.
    private func didChange() {
        hasUnsavedMoves = true
        noteActivity()
        if state?.isComplete == true {
            stopClock()
            saveNow()
            return
        }
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: Self.autosaveDelay)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    // MARK: Stopwatch and app life

    /// The player did something: the stopwatch runs (again).
    private func noteActivity() {
        guard isAppActive, let state, !state.isComplete else { return }
        lastActivity = Date()
        clock.start(at: lastActivity)
        guard idleTask == nil else { return }
        idleTask = Task { [weak self] in
            while let self, !Task.isCancelled {
                let deadline = self.lastActivity.addingTimeInterval(Self.idleDelay)
                let wait = deadline.timeIntervalSinceNow
                if wait <= 0 {
                    // Nobody played for a while: don't count that time.
                    self.clock.pause(at: deadline)
                    self.hasUnsavedTime = true
                    self.idleTask = nil
                    return
                }
                try? await Task.sleep(for: .seconds(wait))
            }
        }
    }

    private func stopClock(at now: Date = Date()) {
        idleTask?.cancel()
        idleTask = nil
        if clock.isRunning {
            clock.pause(at: min(now, lastActivity.addingTimeInterval(Self.idleDelay)))
            hasUnsavedTime = true
        }
    }

    /// The app is on screen again: the stopwatch restarts, and the game is
    /// reloaded if the other device moved on meanwhile.
    public func appBecameActive() {
        isAppActive = true
        noteActivity()
        Task {
            await checkForUpdateFromOtherDevice()
            await refreshSavedGames()
        }
    }

    /// The app goes to the background or is about to quit: the stopwatch
    /// stops and the game is saved before the system can suspend the app.
    public func appWentToBackground() {
        isAppActive = false
        stopClock()
        saveNow(waiting: true)
    }

    /// With iCloud: if the game on the table was saved more recently by the
    /// other device, and nothing was moved here since, take that version.
    func checkForUpdateFromOtherDevice() async {
        guard let store, store.usesICloud, let id = gameID, !hasUnsavedMoves, !isPreparing else { return }
        let summary = await Task.detached(priority: .utility) { store.summary(for: id) }.value
        guard let summary, summary.updatedAt > knownUpdatedAt, gameID == id, !hasUnsavedMoves else { return }
        await resume(id, reloading: true)
    }

    /// Listens for iCloud bringing a new version of the game on the table.
    private func watchCurrentGame() {
        if let watcher { NSFileCoordinator.removeFilePresenter(watcher) }
        watcher = nil
        guard let store, store.usesICloud, let gameID else { return }
        let watcher = GameFileWatcher(url: store.summaryURL(for: gameID)) { [weak self] in
            Task { @MainActor in await self?.checkForUpdateFromOtherDevice() }
        }
        NSFileCoordinator.addFilePresenter(watcher)
        self.watcher = watcher
    }

    // MARK: Camera

    public func fitToTable() {
        guard let state else { return }
        camera = Camera.fitting(state.contentBounds.insetBy(
            dx: -state.cut.knobMargin, dy: -state.cut.knobMargin), in: viewSize)
    }

    public func zoom(by factor: CGFloat) {
        noteActivity()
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
        noteActivity()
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
        traysLeft = state.trayIDs(holding: draggedGroups)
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
        let sourceTrays = traysLeft
        traysLeft = []
        if draggedTray != nil {
            draggedTray = nil
            didChange()
            return
        }
        guard !ids.isEmpty else { return }
        for id in ids where state?.groups[id] != nil {
            // Let go over a tray: it slides into a free place there.
            if state?.dropIntoTray(id) != true { snap(id) }
        }
        // The trays the pieces were taken from close the gaps and shrink.
        if var state {
            state.compactTrays(sourceTrays)
            self.state = state
            if let selectedTrayID, !state.trays.contains(where: { $0.id == selectedTrayID }) {
                self.selectedTrayID = nil
            }
        }
        pruneSelection()
        didChange()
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
        noteActivity()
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
        didChange()
    }

    /// Lines the selected loose pieces up in neat rows where they are.
    public func arrangeSelection() {
        guard var state, !selection.isEmpty else { return }
        let before = state
        state.arrangeGroups(state.zOrder.filter { selection.contains($0) })
        self.state = state
        stateBeforeArranging = before
        didChange()
    }

    /// Puts the pieces back where they were before the last tidy-up.
    public func undoArrange() {
        guard let before = stateBeforeArranging else { return }
        state = before
        stateBeforeArranging = nil
        pruneSelection()
        didChange()
    }

    public func removeTrays() {
        state?.removeTrays()
        selectedTrayID = nil
        didChange()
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
        didChange()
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
        didChange()
    }

    /// Removes the selected tray; its pieces stay where they are.
    public func removeSelectedTray() {
        guard let selectedTrayID else { return }
        state?.removeTray(selectedTrayID)
        self.selectedTrayID = nil
        didChange()
    }

    func pan(by screenDelta: CGSize) {
        noteActivity()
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
        didChange()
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
