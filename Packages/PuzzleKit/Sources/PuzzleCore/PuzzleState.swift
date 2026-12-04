import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Pieces that are stuck together and move as one. At the start every piece
/// is its own group.
///
/// A group places the whole image on the board with one rigid transform:
/// `board = offset + home.rotated(rotation)`. Two groups fit together exactly
/// when they have the same transform, which makes snapping a simple test.
public struct PieceGroup: Codable, Hashable, Identifiable, Sendable {
    public let id: Int
    public internal(set) var pieces: [Int]
    /// Where the image origin (0, 0) lands on the board.
    public internal(set) var offset: CGPoint
    /// Clockwise quarter turns, 0...3.
    public internal(set) var rotation: Int

    public func boardPoint(fromHome point: CGPoint) -> CGPoint {
        offset + point.rotated(quarterTurns: rotation)
    }

    public func homePoint(fromBoard point: CGPoint) -> CGPoint {
        (point - offset).rotated(quarterTurns: -rotation)
    }
}

/// Everything about a puzzle in progress. Codable so it can later be saved
/// and synced between devices.
public struct PuzzleState: Codable, Hashable, Sendable {
    public let cut: PuzzleCut
    public let allowsRotation: Bool
    public private(set) var groups: [Int: PieceGroup]
    /// Group ids from back to front.
    public private(set) var zOrder: [Int]
    private var groupOfPiece: [Int]
    /// Labelled areas of the table where sorted pieces were laid out.
    public internal(set) var trays: [PieceTray] = []

    /// Starts a puzzle with every piece loose, scattered at random in `table`.
    /// No piece centre lands in `free` (the middle of the table, kept clear
    /// for building the puzzle), when given.
    public init(cut: PuzzleCut, allowsRotation: Bool, scatterIn table: CGRect,
                keepingFree free: CGRect? = nil, seed: UInt64) {
        self.cut = cut
        self.allowsRotation = allowsRotation
        var generator = SeededGenerator(seed: seed)
        var groups: [Int: PieceGroup] = [:]
        groups.reserveCapacity(cut.pieceCount)
        for piece in 0..<cut.pieceCount {
            let rotation = allowsRotation ? Int.random(in: 0..<4, using: &generator) : 0
            var target = CGPoint.zero
            for _ in 0..<500 {
                target = CGPoint(
                    x: CGFloat.random(in: table.minX...max(table.minX, table.maxX), using: &generator),
                    y: CGFloat.random(in: table.minY...max(table.minY, table.maxY), using: &generator)
                )
                if !(free?.contains(target) ?? false) { break }
            }
            let offset = target - cut.homeCenter(of: piece).rotated(quarterTurns: rotation)
            groups[piece] = PieceGroup(id: piece, pieces: [piece], offset: offset, rotation: rotation)
        }
        self.groups = groups
        self.zOrder = Array(0..<cut.pieceCount).shuffled(using: &generator)
        self.groupOfPiece = Array(0..<cut.pieceCount)
    }

    /// Where the finished puzzle goes, with a small margin: kept free of
    /// pieces at the start so there is room to build.
    public static func assemblyArea(for cut: PuzzleCut) -> CGRect {
        let gap = TableLayout.cellSize(for: cut) * 0.5
        return CGRect(origin: .zero, size: cut.imageSize).insetBy(dx: -gap, dy: -gap)
    }

    /// The table: the assembly area in the middle and, all around it, a band
    /// about 1.6 times the picture's area where the pieces are spread.
    public static func defaultTable(for cut: PuzzleCut) -> CGRect {
        let inner = assemblyArea(for: cut)
        let image = cut.imageSize
        let band = 1.6 * image.width * image.height
        // Margin m such that (w + 2m)(h + 2m) - w h = band.
        let sum = inner.width + inner.height
        let margin = (-sum + (sum * sum + 4 * band).squareRoot()) / 4
        return inner.insetBy(dx: -margin, dy: -margin)
    }

    // MARK: Reading

    public var orderedGroups: [PieceGroup] { zOrder.compactMap { groups[$0] } }
    public var groupCount: Int { groups.count }
    public var isComplete: Bool { groups.count == 1 }

    /// From 0 (all loose) to 1 (finished).
    public var progress: Double {
        guard cut.pieceCount > 1 else { return 1 }
        return Double(cut.pieceCount - groups.count) / Double(cut.pieceCount - 1)
    }

    public func groupID(ofPiece piece: Int) -> Int { groupOfPiece[piece] }

    public func group(containing piece: Int) -> PieceGroup {
        groups[groupOfPiece[piece]]!
    }

    public func boardCenter(ofPiece piece: Int) -> CGPoint {
        group(containing: piece).boardPoint(fromHome: cut.homeCenter(of: piece))
    }

    /// The topmost group whose piece body covers `point`, if any. Groups
    /// left out by `include` are skipped, as if they weren't on the table.
    public func groupID(at point: CGPoint, where include: (PieceGroup) -> Bool = { _ in true }) -> Int? {
        let w = cut.pieceSize.width, h = cut.pieceSize.height
        for id in zOrder.reversed() {
            guard let group = groups[id], include(group) else { continue }
            let local = group.homePoint(fromBoard: point)
            let column = Int((local.x / w).rounded(.down))
            let row = Int((local.y / h).rounded(.down))
            if let piece = cut.piece(row: row, column: column), groupOfPiece[piece] == id {
                return id
            }
        }
        return nil
    }

    /// Pieces that aren't joined to any other yet.
    public var loosePieces: [Int] {
        groups.values.filter { $0.pieces.count == 1 }.map { $0.pieces[0] }.sorted()
    }

    /// Groups that have at least one piece centre inside `rect`.
    public func groupIDs(in rect: CGRect) -> [Int] {
        zOrder.filter { id in
            guard let group = groups[id] else { return false }
            return group.pieces.contains { rect.contains(group.boardPoint(fromHome: cut.homeCenter(of: $0))) }
        }
    }

    /// The centre of a group on the board (average of its piece centres).
    public func boardCenter(ofGroup id: Int) -> CGPoint? {
        guard let group = groups[id] else { return nil }
        return group.boardPoint(fromHome: homeCentroid(of: group))
    }

    /// Everything on the table: the scatter area, the trays and every piece.
    public var contentBounds: CGRect {
        var bounds = Self.defaultTable(for: cut)
        for tray in trays { bounds = bounds.union(tray.frame) }
        for group in groups.values {
            for piece in group.pieces {
                let center = group.boardPoint(fromHome: cut.homeCenter(of: piece))
                bounds = bounds.union(CGRect(origin: center, size: .zero))
            }
        }
        return bounds
    }

    // MARK: Moving

    /// Moves a group so its centre lands on `point`, keeping its rotation.
    public mutating func placeGroup(_ id: Int, centeredAt point: CGPoint) {
        guard let group = groups[id] else { return }
        let offset = point - homeCentroid(of: group).rotated(quarterTurns: group.rotation)
        groups[id]?.offset = offset
    }

    /// Puts the given groups on top, keeping their order among themselves.
    public mutating func bringToFront(_ ids: Set<Int>) {
        let moved = zOrder.filter { ids.contains($0) }
        zOrder.removeAll { ids.contains($0) }
        zOrder.append(contentsOf: moved)
    }

    public mutating func bringToFront(_ id: Int) {
        guard let index = zOrder.firstIndex(of: id) else { return }
        zOrder.remove(at: index)
        zOrder.append(id)
    }

    public mutating func moveGroup(_ id: Int, by delta: CGPoint) {
        guard let current = groups[id]?.offset else { return }
        groups[id]?.offset = current + delta
    }

    /// Turns a group a quarter turn around its own centre. Does nothing when
    /// the puzzle has rotation turned off.
    public mutating func rotateGroup(_ id: Int, clockwise: Bool = true) {
        guard allowsRotation, let group = groups[id] else { return }
        let centroid = homeCentroid(of: group)
        let pivot = group.boardPoint(fromHome: centroid)
        let rotation = Rotation.normalize(group.rotation + (clockwise ? 1 : -1))
        groups[id]?.rotation = rotation
        groups[id]?.offset = pivot - centroid.rotated(quarterTurns: rotation)
    }

    /// After a drop: joins every neighbouring group that lines up within
    /// `tolerance` (board units) and has the same rotation. The dropped group
    /// slides onto the group it joins. Returns how many groups were joined.
    @discardableResult
    public mutating func snapGroup(_ id: Int, tolerance: CGFloat) -> Int {
        var merges = 0
        var searching = true
        while searching {
            searching = false
            guard let group = groups[id] else { break }
            search: for piece in group.pieces {
                for neighbour in cut.neighbours(of: piece) {
                    let otherID = groupOfPiece[neighbour]
                    guard otherID != id, let other = groups[otherID] else { continue }
                    guard other.rotation == group.rotation,
                          (other.offset - group.offset).length <= tolerance else { continue }
                    merge(otherID, into: id, adoptingOffset: other.offset)
                    merges += 1
                    searching = true
                    break search
                }
            }
        }
        return merges
    }

    private mutating func merge(_ otherID: Int, into id: Int, adoptingOffset offset: CGPoint) {
        guard let other = groups.removeValue(forKey: otherID) else { return }
        groups[id]?.offset = offset
        groups[id]?.pieces.append(contentsOf: other.pieces)
        for piece in other.pieces { groupOfPiece[piece] = id }
        zOrder.removeAll { $0 == otherID }
    }

    private func homeCentroid(of group: PieceGroup) -> CGPoint {
        var sum = CGPoint.zero
        for piece in group.pieces { sum = sum + cut.homeCenter(of: piece) }
        return sum * (1 / CGFloat(group.pieces.count))
    }
}
