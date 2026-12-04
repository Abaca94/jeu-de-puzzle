import XCTest
@testable import PuzzleCore

final class GameClockTests: XCTestCase {
    func testCountsOnlyWhileRunning() {
        let t0 = Date(timeIntervalSinceReferenceDate: 1000)
        var clock = GameClock()
        XCTAssertEqual(clock.elapsed(at: t0), 0)
        clock.start(at: t0)
        XCTAssertTrue(clock.isRunning)
        XCTAssertEqual(clock.elapsed(at: t0 + 30), 30)
        clock.pause(at: t0 + 30)
        XCTAssertFalse(clock.isRunning)
        XCTAssertEqual(clock.elapsed(at: t0 + 500), 30)
        clock.start(at: t0 + 600)
        XCTAssertEqual(clock.elapsed(at: t0 + 610), 40)
    }

    func testStartAndPauseTwiceChangeNothing() {
        let t0 = Date(timeIntervalSinceReferenceDate: 0)
        var clock = GameClock(elapsed: 100)
        clock.start(at: t0)
        clock.start(at: t0 + 50) // still counting from t0
        XCTAssertEqual(clock.elapsed(at: t0 + 60), 160)
        clock.pause(at: t0 + 60)
        clock.pause(at: t0 + 90)
        XCTAssertEqual(clock.elapsed(at: t0 + 90), 160)
    }

    func testPausingBeforeTheStartCountsNothing() {
        let t0 = Date(timeIntervalSinceReferenceDate: 0)
        var clock = GameClock(elapsed: 10)
        clock.start(at: t0)
        clock.pause(at: t0 - 5)
        XCTAssertEqual(clock.elapsed(), 10)
    }

    func testFormat() {
        XCTAssertEqual(GameClock.format(0), "0:00")
        XCTAssertEqual(GameClock.format(65.9), "1:05")
        XCTAssertEqual(GameClock.format(3600), "1:00:00")
        XCTAssertEqual(GameClock.format(3723), "1:02:03")
        XCTAssertEqual(GameClock.format(-4), "0:00")
    }
}

final class GameStoreTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("GameStoreTests-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    /// A game in progress: rotations, a few pieces joined, a manual tray.
    private func playedState() -> PuzzleState {
        let cut = PuzzleCut.random(rows: 4, columns: 5, pieceSize: CGSize(width: 90, height: 70), seed: 9)
        var state = PuzzleState(cut: cut, allowsRotation: true, scatterIn: PuzzleState.defaultTable(for: cut),
                                keepingFree: PuzzleState.assemblyArea(for: cut), seed: 3)
        let first = state.groupID(ofPiece: 0)
        while state.groups[first]!.rotation != 0 { state.rotateGroup(first) }
        state.moveGroup(first, by: CGPoint(x: 500, y: 500) - state.groups[first]!.offset)
        let second = state.groupID(ofPiece: 1)
        while state.groups[second]!.rotation != 0 { state.rotateGroup(second) }
        state.moveGroup(second, by: CGPoint(x: 503, y: 498) - state.groups[second]!.offset)
        XCTAssertEqual(state.snapGroup(second, tolerance: 20), 1)
        _ = state.addTray(title: "Ciel", near: CGPoint(x: -400, y: -400))
        state.rotateGroup(state.groupID(ofPiece: 7))
        return state
    }

    private func game(_ state: PuzzleState, title: String = "Les Nymphéas", updatedAt: Date) -> SavedGame {
        SavedGame(id: UUID(), title: title, state: state, elapsed: 754.25,
                  createdAt: updatedAt - 3600, updatedAt: updatedAt)
    }

    func testSavedGameKeepsEverythingThroughJSON() throws {
        let original = game(playedState(), updatedAt: Date())
        let decoded = try JSONDecoder().decode(SavedGame.self, from: JSONEncoder().encode(original))
        XCTAssertEqual(decoded, original)
        XCTAssertEqual(decoded.state.groupCount, 19)
        XCTAssertEqual(decoded.state.trays.map(\.title), ["Ciel"])
        XCTAssertEqual(decoded.summary.pieceCount, 20)
        XCTAssertEqual(decoded.summary.progress, original.state.progress)
        XCTAssertEqual(decoded.summary.updatedAt, original.summary.updatedAt)
    }

    func testCreateListLoadAndDelete() throws {
        let store = GameStore(directory: directory)
        let older = game(playedState(), title: "Ancienne", updatedAt: Date(timeIntervalSinceReferenceDate: 1000))
        let newer = game(playedState(), title: "Récente", updatedAt: Date(timeIntervalSinceReferenceDate: 2000))
        try store.create(older, image: Data([1, 2, 3]), thumbnail: Data([4]))
        try store.create(newer, image: Data([5, 6]), thumbnail: nil)
        // Not games: ignored.
        try FileManager.default.createDirectory(at: directory.appendingPathComponent("autre"),
                                                withIntermediateDirectories: true)

        XCTAssertEqual(store.summaries().map(\.title), ["Récente", "Ancienne"])
        XCTAssertEqual(try store.load(older.id), older)
        XCTAssertEqual(try store.imageData(for: older.id), Data([1, 2, 3]))
        XCTAssertEqual(store.thumbnailData(for: older.id), Data([4]))
        XCTAssertNil(store.thumbnailData(for: newer.id))

        try store.delete(newer.id)
        XCTAssertEqual(store.summaries().map(\.id), [older.id])
        XCTAssertThrowsError(try store.load(newer.id))
    }

    func testSavingUpdatesTheGameAndItsSummary() throws {
        let store = GameStore(directory: directory)
        var saved = game(playedState(), updatedAt: Date(timeIntervalSinceReferenceDate: 1000))
        try store.create(saved, image: Data([0]), thumbnail: nil)

        var state = saved.state
        state.moveGroup(state.groupID(ofPiece: 12), by: CGPoint(x: 40, y: -25))
        saved = SavedGame(id: saved.id, title: saved.summary.title, state: state, elapsed: 900,
                          createdAt: saved.summary.createdAt, updatedAt: Date(timeIntervalSinceReferenceDate: 5000))
        try store.save(saved)
        XCTAssertEqual(try store.load(saved.id).state, state)
        XCTAssertEqual(store.summary(for: saved.id)?.elapsed, 900)
        XCTAssertEqual(store.summary(for: saved.id)?.updatedAt, Date(timeIntervalSinceReferenceDate: 5000))
    }

    func testSavesWithoutWaitingKeepTheirOrder() throws {
        let store = GameStore(directory: directory)
        let first = game(playedState(), updatedAt: Date(timeIntervalSinceReferenceDate: 1))
        try store.create(first, image: Data([0]), thumbnail: nil)
        for second in 2...20 {
            store.saveLater(SavedGame(id: first.id, title: "\(second)", state: first.state, elapsed: Double(second),
                                      createdAt: first.summary.createdAt,
                                      updatedAt: Date(timeIntervalSinceReferenceDate: Double(second))))
        }
        // A save that waits comes after every earlier one.
        try store.save(SavedGame(id: first.id, title: "dernière", state: first.state, elapsed: 99,
                                 createdAt: first.summary.createdAt, updatedAt: Date(timeIntervalSinceReferenceDate: 99)))
        XCTAssertEqual(store.summary(for: first.id)?.title, "dernière")
        XCTAssertEqual(store.summary(for: first.id)?.elapsed, 99)
    }

    func testSavingADeletedGameDoesNotBringItBack() throws {
        let store = GameStore(directory: directory)
        let saved = game(playedState(), updatedAt: Date())
        try store.create(saved, image: Data([0]), thumbnail: nil)
        try store.delete(saved.id)
        try store.save(saved)
        XCTAssertTrue(store.summaries().isEmpty)
    }

    func testRefusesAGameFromANewerVersion() throws {
        let store = GameStore(directory: directory)
        let saved = game(playedState(), updatedAt: Date())
        try store.create(saved, image: Data([0]), thumbnail: nil)
        var future = saved
        future.version = SavedGame.currentVersion + 1
        let url = directory.appendingPathComponent(saved.id.uuidString).appendingPathComponent("game.json")
        try JSONEncoder().encode(future).write(to: url)
        XCTAssertThrowsError(try store.load(saved.id)) { error in
            XCTAssertEqual(error as? GameStoreError, .newerVersion)
        }
    }

    func testMovesGamesToAnotherStore() throws {
        let local = GameStore(directory: directory.appendingPathComponent("local"))
        let other = GameStore(directory: directory.appendingPathComponent("other"))
        let first = game(playedState(), title: "A", updatedAt: Date(timeIntervalSinceReferenceDate: 10))
        let second = game(playedState(), title: "B", updatedAt: Date(timeIntervalSinceReferenceDate: 20))
        try local.create(first, image: Data([1]), thumbnail: nil)
        try local.create(second, image: Data([2]), thumbnail: nil)
        // Already there: kept as it is.
        try other.create(second, image: Data([9]), thumbnail: nil)

        local.moveGames(to: other)
        XCTAssertEqual(Set(other.summaries().map(\.title)), ["A", "B"])
        XCTAssertEqual(try other.imageData(for: first.id), Data([1]))
        XCTAssertEqual(try other.imageData(for: second.id), Data([9]))
        XCTAssertEqual(local.summaries().map(\.title), ["B"])
    }

    func testSendsAGameToAnotherDevice() throws {
        let mac = GameStore(directory: directory.appendingPathComponent("mac"))
        let iPad = GameStore(directory: directory.appendingPathComponent("ipad"))
        let saved = game(playedState(), updatedAt: Date(timeIntervalSinceReferenceDate: 100))
        try mac.create(saved, image: Data([7, 7, 7]), thumbnail: Data([1]))

        let received = try iPad.importArchive(mac.archive(saved.id))
        XCTAssertEqual(received.id, saved.id)
        XCTAssertEqual(try iPad.load(saved.id), saved)
        XCTAssertEqual(try iPad.imageData(for: saved.id), Data([7, 7, 7]))
        XCTAssertEqual(iPad.thumbnailData(for: saved.id), Data([1]))
    }

    func testImportKeepsTheVersionPlayedLast() throws {
        let mac = GameStore(directory: directory.appendingPathComponent("mac"))
        let iPad = GameStore(directory: directory.appendingPathComponent("ipad"))
        let first = game(playedState(), updatedAt: Date(timeIntervalSinceReferenceDate: 100))
        try mac.create(first, image: Data([1]), thumbnail: nil)
        let sentEarly = try mac.archive(first.id)

        // Played further on the iPad, then sent back.
        try iPad.importArchive(sentEarly)
        var state = first.state
        state.moveGroup(state.groupID(ofPiece: 15), by: CGPoint(x: 10, y: 10))
        let later = SavedGame(id: first.id, title: first.summary.title, state: state, elapsed: 2000,
                              createdAt: first.summary.createdAt, updatedAt: Date(timeIntervalSinceReferenceDate: 300))
        try iPad.save(later)
        XCTAssertEqual(try mac.importArchive(iPad.archive(first.id)).elapsed, 2000)
        XCTAssertEqual(try mac.load(first.id), later)

        // An old copy arriving afterwards doesn't undo that.
        XCTAssertEqual(try mac.importArchive(sentEarly).updatedAt, later.summary.updatedAt)
        XCTAssertEqual(try mac.load(first.id), later)
    }

    func testRejectsFilesThatAreNotGames() {
        let store = GameStore(directory: directory)
        XCTAssertThrowsError(try store.importArchive(Data("bonjour".utf8))) { error in
            XCTAssertEqual(error as? GameStoreError, .notAGame)
        }
        XCTAssertTrue(store.summaries().isEmpty)
    }
}
