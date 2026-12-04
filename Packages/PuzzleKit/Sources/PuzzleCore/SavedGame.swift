import Foundation

/// The game's stopwatch. It only counts while the game is on screen: it is
/// paused when the app goes to the background and once the puzzle is done.
public struct GameClock: Hashable, Sendable {
    /// Time counted before the current run.
    public private(set) var accumulated: TimeInterval
    /// When the current run started, if the clock is running.
    public private(set) var runningSince: Date?

    public init(elapsed: TimeInterval = 0) {
        accumulated = max(0, elapsed)
    }

    public var isRunning: Bool { runningSince != nil }

    /// Starts counting. Does nothing if the clock already runs.
    public mutating func start(at now: Date = Date()) {
        guard runningSince == nil else { return }
        runningSince = now
    }

    /// Stops counting and keeps the time so far. Does nothing if stopped.
    public mutating func pause(at now: Date = Date()) {
        guard let start = runningSince else { return }
        accumulated += max(0, now.timeIntervalSince(start))
        runningSince = nil
    }

    public func elapsed(at now: Date = Date()) -> TimeInterval {
        guard let start = runningSince else { return accumulated }
        return accumulated + max(0, now.timeIntervalSince(start))
    }

    /// "4:05" under an hour, "1:02:03" after.
    public static func format(_ seconds: TimeInterval) -> String {
        let total = Int(max(0, seconds).rounded(.down))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        func two(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
        return h > 0 ? "\(h):\(two(m)):\(two(s))" : "\(m):\(two(s))"
    }
}

/// What the list of games shows, kept in its own small file so the list
/// opens fast even with big puzzles.
public struct GameSummary: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var pieceCount: Int
    /// From 0 to 1.
    public var progress: Double
    public var isComplete: Bool
    /// Seconds on the stopwatch.
    public var elapsed: TimeInterval
    public var createdAt: Date
    public var updatedAt: Date

    public init(id: UUID, title: String, pieceCount: Int, progress: Double, isComplete: Bool,
                elapsed: TimeInterval, createdAt: Date, updatedAt: Date) {
        self.id = id
        self.title = title
        self.pieceCount = pieceCount
        self.progress = progress
        self.isComplete = isComplete
        self.elapsed = elapsed
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

/// A puzzle in progress as written to disk: every piece position and
/// rotation, the trays, and the stopwatch. The picture is saved next to it.
public struct SavedGame: Codable, Hashable, Sendable {
    public static let currentVersion = 1

    public var version: Int
    public var summary: GameSummary
    public var state: PuzzleState

    public init(id: UUID, title: String, state: PuzzleState, elapsed: TimeInterval,
                createdAt: Date, updatedAt: Date = Date()) {
        version = Self.currentVersion
        self.state = state
        summary = GameSummary(id: id, title: title, pieceCount: state.cut.pieceCount,
                              progress: state.progress, isComplete: state.isComplete,
                              elapsed: elapsed, createdAt: createdAt, updatedAt: updatedAt)
    }

    public var id: UUID { summary.id }
}

/// The file sent from one device to the other.
struct GameArchive: Codable {
    static let formatName = "puzzle-partie"
    static let fileExtension = "puzzle"

    var format = formatName
    var game: SavedGame
    var image: Data
    var thumbnail: Data?
}

public enum GameStoreError: LocalizedError {
    case notFound
    case newerVersion
    case notAGame

    public var errorDescription: String? {
        switch self {
        case .notFound: return "Cette partie est introuvable. Elle est peut-être encore en cours de téléchargement depuis iCloud."
        case .newerVersion: return "Cette partie a été enregistrée par une version plus récente de l'app."
        case .notAGame: return "Ce fichier n'est pas une partie de Puzzle."
        }
    }
}

/// Saved games, one folder per game:
///
///     <directory>/<uuid>/summary.json   what the list shows
///     <directory>/<uuid>/game.json      the whole game
///     <directory>/<uuid>/image.jpg      the picture
///     <directory>/<uuid>/thumbnail.jpg  a small copy for the list
///
/// The directory is in the app's iCloud container when iCloud is set up
/// (games then follow the player from Mac to iPad), or on the device.
/// Every write goes through one serial queue, in the order it was asked.
public final class GameStore: @unchecked Sendable {
    public let directory: URL
    public let usesICloud: Bool
    private let queue = DispatchQueue(label: "PuzzleCore.GameStore")
    private let fileManager = FileManager()

    static let summaryFile = "summary.json"
    static let gameFile = "game.json"
    static let imageFile = "image.jpg"
    static let thumbnailFile = "thumbnail.jpg"
    /// Extension of the file a game is sent in.
    public static let archiveExtension = GameArchive.fileExtension

    public init(directory: URL, usesICloud: Bool = false) {
        self.directory = directory
        self.usesICloud = usesICloud
    }

    /// Games kept on this device only.
    public static var localDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Parties", isDirectory: true)
    }

    /// The games folder in the app's iCloud container, or nil when iCloud
    /// isn't available (not signed in, or the app has no iCloud capability).
    /// Can be slow the first time: never call it on the main thread.
    public static func iCloudDirectory() -> URL? {
        guard let container = FileManager.default.url(forUbiquityContainerIdentifier: nil) else { return nil }
        return container.appendingPathComponent("Parties", isDirectory: true)
    }

    /// The iCloud store when available, else the local one. Games saved on
    /// the device before iCloud was turned on are moved to iCloud.
    public static func makeDefault() -> GameStore {
        let local = GameStore(directory: localDirectory)
        guard let cloudDirectory = iCloudDirectory() else { return local }
        let cloud = GameStore(directory: cloudDirectory, usesICloud: true)
        do {
            try FileManager.default.createDirectory(at: cloudDirectory, withIntermediateDirectories: true)
        } catch {
            return local
        }
        local.moveGames(to: cloud)
        return cloud
    }

    func folder(for id: UUID) -> URL {
        directory.appendingPathComponent(id.uuidString, isDirectory: true)
    }

    /// The small file rewritten at every save: watch it to see another
    /// device's saves arrive.
    public func summaryURL(for id: UUID) -> URL {
        folder(for: id).appendingPathComponent(Self.summaryFile)
    }

    // MARK: Writing

    /// Writes a new game with its picture.
    public func create(_ game: SavedGame, image: Data, thumbnail: Data?) throws {
        try queue.sync {
            let folder = folder(for: game.id)
            try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
            try write(image, to: folder.appendingPathComponent(Self.imageFile))
            if let thumbnail {
                try write(thumbnail, to: folder.appendingPathComponent(Self.thumbnailFile))
            }
            try writeGame(game, in: folder)
        }
    }

    /// Saves the game now, waiting until it is on disk.
    public func save(_ game: SavedGame) throws {
        try queue.sync { try writeGame(game, in: folder(for: game.id)) }
    }

    /// Saves the game without waiting. Saves still happen in the order asked.
    public func saveLater(_ game: SavedGame) {
        queue.async { try? self.writeGame(game, in: self.folder(for: game.id)) }
    }

    public func delete(_ id: UUID) throws {
        try queue.sync {
            let folder = folder(for: id)
            guard fileManager.fileExists(atPath: folder.path) else { return }
            var coordinationError: NSError?
            var removeError: Error?
            NSFileCoordinator().coordinate(writingItemAt: folder, options: .forDeleting, error: &coordinationError) { url in
                do { try self.fileManager.removeItem(at: url) } catch { removeError = error }
            }
            if let error = coordinationError ?? removeError { throw error }
        }
    }

    private func writeGame(_ game: SavedGame, in folder: URL) throws {
        // A game deleted meanwhile stays deleted.
        guard fileManager.fileExists(atPath: folder.path) else { return }
        // Dates stay exact (seconds as a number), so a save made by another
        // device can be told apart from our own.
        let encoder = JSONEncoder()
        try write(encoder.encode(game), to: folder.appendingPathComponent(Self.gameFile))
        try write(encoder.encode(game.summary), to: folder.appendingPathComponent(Self.summaryFile))
    }

    private func write(_ data: Data, to url: URL) throws {
        var coordinationError: NSError?
        var writeError: Error?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &coordinationError) { url in
            do { try data.write(to: url, options: .atomic) } catch { writeError = error }
        }
        if let error = coordinationError ?? writeError { throw error }
    }

    // MARK: Reading

    /// Every game whose summary is here, most recently played first. With
    /// iCloud, also asks for files not yet on this device to be downloaded
    /// (they appear in a later call).
    public func summaries() -> [GameSummary] {
        downloadMissingFiles(in: directory)
        guard let names = try? fileManager.contentsOfDirectory(atPath: directory.path) else { return [] }
        var result: [GameSummary] = []
        for name in names {
            guard let id = UUID(uuidString: name) else { continue }
            if let summary = summary(for: id) { result.append(summary) }
        }
        return result.sorted { $0.updatedAt > $1.updatedAt }
    }

    public func summary(for id: UUID) -> GameSummary? {
        let folder = folder(for: id)
        downloadMissingFiles(in: folder)
        guard let data = try? read(folder.appendingPathComponent(Self.summaryFile)) else { return nil }
        return try? Self.decoder.decode(GameSummary.self, from: data)
    }

    public func load(_ id: UUID) throws -> SavedGame {
        let url = folder(for: id).appendingPathComponent(Self.gameFile)
        downloadMissingFiles(in: folder(for: id))
        guard let data = try? read(url) else { throw GameStoreError.notFound }
        // Peek at the version first, so a newer format gets a clear message.
        struct Header: Decodable { var version: Int }
        if let header = try? Self.decoder.decode(Header.self, from: data), header.version > SavedGame.currentVersion {
            throw GameStoreError.newerVersion
        }
        return try Self.decoder.decode(SavedGame.self, from: data)
    }

    public func imageData(for id: UUID) throws -> Data {
        guard let data = try? read(folder(for: id).appendingPathComponent(Self.imageFile)) else {
            throw GameStoreError.notFound
        }
        return data
    }

    public func thumbnailData(for id: UUID) -> Data? {
        try? read(folder(for: id).appendingPathComponent(Self.thumbnailFile))
    }

    private static var decoder: JSONDecoder { JSONDecoder() }

    /// A coordinated read: with iCloud it waits for a file being written and
    /// downloads one that is only in the cloud. When two devices saved the
    /// same game at once, the version iCloud chose is kept.
    private func read(_ url: URL) throws -> Data {
        var coordinationError: NSError?
        var result: Result<Data, Error> = .failure(GameStoreError.notFound)
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { url in
            result = Result { try Data(contentsOf: url) }
        }
        if let coordinationError { throw coordinationError }
        if usesICloud { resolveConflicts(at: url) }
        return try result.get()
    }

    private func resolveConflicts(at url: URL) {
        guard let conflicts = NSFileVersion.unresolvedConflictVersionsOfItem(at: url), !conflicts.isEmpty else { return }
        for version in conflicts { version.isResolved = true }
        try? NSFileVersion.removeOtherVersionsOfItem(at: url)
    }

    /// iCloud keeps files that aren't downloaded yet as hidden placeholders
    /// named ".name.icloud": ask for the real ones.
    private func downloadMissingFiles(in folder: URL) {
        guard usesICloud, let names = try? fileManager.contentsOfDirectory(atPath: folder.path) else { return }
        for name in names where name.hasPrefix(".") && name.hasSuffix(".icloud") {
            let real = String(name.dropFirst().dropLast(".icloud".count))
            try? fileManager.startDownloadingUbiquitousItem(at: folder.appendingPathComponent(real))
        }
        // Also covers files that exist but are stale or "dataless" on Mac.
        for name in names where !name.hasPrefix(".") {
            try? fileManager.startDownloadingUbiquitousItem(at: folder.appendingPathComponent(name))
        }
    }

    // MARK: Sending a game to another device

    /// One game in a single file (state, picture and thumbnail), to send
    /// with AirDrop or through the Files app.
    public func archive(_ id: UUID) throws -> Data {
        let archive = GameArchive(game: try load(id), image: try imageData(for: id),
                                  thumbnail: thumbnailData(for: id))
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        return try encoder.encode(archive)
    }

    /// Adds a game received from another device. If this device already has
    /// it, the most recently played version is kept. Returns the summary of
    /// the version kept.
    @discardableResult
    public func importArchive(_ data: Data) throws -> GameSummary {
        guard let archive = try? PropertyListDecoder().decode(GameArchive.self, from: data),
              archive.format == GameArchive.formatName else {
            throw GameStoreError.notAGame
        }
        guard archive.game.version <= SavedGame.currentVersion else { throw GameStoreError.newerVersion }
        if let existing = summary(for: archive.game.id), existing.updatedAt >= archive.game.summary.updatedAt {
            return existing
        }
        try? delete(archive.game.id)
        try create(archive.game, image: archive.image, thumbnail: archive.thumbnail)
        return archive.game.summary
    }

    // MARK: Moving to iCloud

    /// Moves every game of this store into `other`, skipping games already
    /// there. Used once iCloud is turned on, so earlier games follow along.
    public func moveGames(to other: GameStore) {
        guard let names = try? fileManager.contentsOfDirectory(atPath: directory.path) else { return }
        for name in names where UUID(uuidString: name) != nil {
            let source = directory.appendingPathComponent(name, isDirectory: true)
            let destination = other.directory.appendingPathComponent(name, isDirectory: true)
            guard !fileManager.fileExists(atPath: destination.path) else { continue }
            if other.usesICloud {
                try? fileManager.setUbiquitous(true, itemAt: source, destinationURL: destination)
            } else {
                try? fileManager.createDirectory(at: other.directory, withIntermediateDirectories: true)
                try? fileManager.moveItem(at: source, to: destination)
            }
        }
    }
}

/// Calls `onChange` when a file is changed by someone else, for example
/// by iCloud bringing a save made on the other device.
public final class GameFileWatcher: NSObject, NSFilePresenter, @unchecked Sendable {
    public let presentedItemURL: URL?
    public let presentedItemOperationQueue: OperationQueue
    private let onChange: @Sendable () -> Void

    public init(url: URL, onChange: @escaping @Sendable () -> Void) {
        presentedItemURL = url
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        presentedItemOperationQueue = queue
        self.onChange = onChange
    }

    public func presentedItemDidChange() { onChange() }
}
