import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// A labelled area of the table where sorted pieces are laid out in rows,
/// like the boxes or trays real puzzlers use.
public struct PieceTray: Codable, Hashable, Identifiable, Sendable {
    public var id: Int
    public var title: String
    public var pieceCount: Int
    public var origin: CGPoint
    public var size: CGSize
    /// Made by the player: kept, with its pieces, when tidying up automatically.
    public var isManual: Bool = false

    public var frame: CGRect { CGRect(origin: origin, size: size) }
}

/// Which loose pieces stand out on the table. The others are dimmed and
/// can't be picked up, so they don't get in the way.
public enum PieceFilter: String, CaseIterable, Identifiable, Sendable {
    case all, edges, inner

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .all: return "Toutes les pièces"
        case .edges: return "Bords seulement"
        case .inner: return "Intérieur seulement"
        }
    }

    /// Groups of two pieces or more are always shown.
    public func includes(_ group: PieceGroup, in cut: PuzzleCut) -> Bool {
        guard group.pieces.count == 1 else { return true }
        switch self {
        case .all: return true
        case .edges: return cut.isEdgePiece(group.pieces[0])
        case .inner: return !cut.isEdgePiece(group.pieces[0])
        }
    }
}

/// The ways of tidying up the loose pieces.
public enum SortMode: String, CaseIterable, Identifiable, Sendable {
    /// Corners and edges in one tray, inner pieces in another.
    case edgesApart
    /// Edges in one tray, inner pieces in one tray per colour.
    case byColor
    /// Every loose piece in neat rows, in no particular order.
    case spread

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .edgesApart: return "Séparer les bords"
        case .byColor: return "Classer par couleur"
        case .spread: return "Étaler sans trier"
        }
    }
}

public extension PuzzleCut {
    /// A piece with at least one flat side.
    func isEdgePiece(_ piece: Int) -> Bool {
        let r = row(of: piece), c = column(of: piece)
        return r == 0 || c == 0 || r == rows - 1 || c == columns - 1
    }

    /// A piece with two flat sides.
    func isCornerPiece(_ piece: Int) -> Bool {
        let r = row(of: piece), c = column(of: piece)
        return (r == 0 || r == rows - 1) && (c == 0 || c == columns - 1)
    }
}

/// Lays pieces out in trays and grids. Pure geometry, so it can be tested.
public enum TableLayout {
    /// Room for one piece, knobs and a quarter turn included, plus a small gap.
    public static func cellSize(for cut: PuzzleCut) -> CGFloat {
        max(cut.pieceSize.width, cut.pieceSize.height) * 1.5
    }

    /// Room above the slots for the tray's title.
    public static func headerHeight(cell: CGFloat) -> CGFloat { cell * 0.6 }
    /// Margin around the slots.
    public static func trayPadding(cell: CGFloat) -> CGFloat { cell * 0.3 }

    /// Outer size of a tray holding `columns × rows` pieces.
    public static func traySize(columns: Int, rows: Int, cell: CGFloat) -> CGSize {
        CGSize(width: CGFloat(columns) * cell + 2 * trayPadding(cell: cell),
               height: headerHeight(cell: cell) + CGFloat(rows) * cell + trayPadding(cell: cell))
    }

    /// Centres of the places for pieces in a tray, row by row.
    public static func slots(of tray: PieceTray, cell: CGFloat) -> [CGPoint] {
        let padding = trayPadding(cell: cell)
        let header = headerHeight(cell: cell)
        let columns = max(1, Int((tray.size.width - 2 * padding) / cell + 0.001))
        let rows = max(0, Int((tray.size.height - header - padding) / cell + 0.001))
        var slots: [CGPoint] = []
        for row in 0..<rows {
            for column in 0..<columns {
                slots.append(CGPoint(x: tray.origin.x + padding + (CGFloat(column) + 0.5) * cell,
                                     y: tray.origin.y + header + (CGFloat(row) + 0.5) * cell))
            }
        }
        return slots
    }

    /// One tray to lay out: its title and its pieces in order.
    public struct Plan: Sendable {
        public var title: String
        public var pieces: [Int]

        public init(title: String, pieces: [Int]) {
            self.title = title
            self.pieces = pieces
        }
    }

    /// Lays the trays out left to right in rows under `area` (the scatter
    /// table), wrapping at its width. Returns the trays and where each piece
    /// centre goes. Empty plans get no tray.
    public static func trays(for plans: [Plan], below area: CGRect, cut: PuzzleCut, firstID: Int = 0)
        -> (trays: [PieceTray], centers: [Int: CGPoint]) {
        let cell = cellSize(for: cut)
        let padding = trayPadding(cell: cell)
        let header = headerHeight(cell: cell)
        let gap = cell * 0.6
        let maxWidth = max(area.width, cell * 6 + 2 * padding)
        let maxColumns = max(1, Int((maxWidth - 2 * padding) / cell))

        var trays: [PieceTray] = []
        var centers: [Int: CGPoint] = [:]
        var x = area.minX
        var y = area.maxY + gap
        var rowHeight: CGFloat = 0

        for plan in plans where !plan.pieces.isEmpty {
            let count = plan.pieces.count
            // A bit wider than tall, like the table.
            let columns = min(maxColumns, max(1, Int((Double(count) * 1.6).squareRoot().rounded(.up))))
            let rows = (count + columns - 1) / columns
            let size = traySize(columns: columns, rows: rows, cell: cell)
            if x > area.minX, x + size.width > area.minX + maxWidth {
                x = area.minX
                y += rowHeight + gap
                rowHeight = 0
            }
            let tray = PieceTray(id: firstID + trays.count, title: plan.title, pieceCount: count,
                                 origin: CGPoint(x: x, y: y), size: size)
            trays.append(tray)
            let start = CGPoint(x: x + padding, y: y + header)
            for (piece, center) in grid(plan.pieces, topLeft: start, columns: columns, cell: cell) {
                centers[piece] = center
            }
            x += size.width + gap
            rowHeight = max(rowHeight, size.height)
        }
        return (trays, centers)
    }

    /// Piece centres in a grid of `columns`, filled row by row.
    public static func grid(_ pieces: [Int], topLeft: CGPoint, columns: Int, cell: CGFloat) -> [Int: CGPoint] {
        var centers: [Int: CGPoint] = [:]
        let columns = max(1, columns)
        for (index, piece) in pieces.enumerated() {
            centers[piece] = CGPoint(x: topLeft.x + (CGFloat(index % columns) + 0.5) * cell,
                                     y: topLeft.y + (CGFloat(index / columns) + 0.5) * cell)
        }
        return centers
    }
}

public extension PuzzleState {
    /// Tidies every loose piece into labelled trays under the table. Pieces
    /// already joined to others stay where they are. `colors` gives each
    /// piece's main colour (indexed by piece id); without it, pieces keep a
    /// random order.
    mutating func arrangeLoosePieces(_ mode: SortMode, colors: [PieceColor]) {
        let hasColors = colors.count == cut.pieceCount
        // Never in piece-id order: that is the solution, row by row.
        let rank = Dictionary(uniqueKeysWithValues: zOrder.enumerated().map { ($0.element, $0.offset) })
        // Pieces the player put in their own trays stay there.
        let manual = trays.filter(\.isManual)
        let kept = Set(loosePieces.filter { piece in
            let center = boardCenter(ofPiece: piece)
            return manual.contains { $0.frame.contains(center) }
        })
        let loose = loosePieces.filter { !kept.contains($0) }
            .sorted { (rank[groupID(ofPiece: $0)] ?? 0) < (rank[groupID(ofPiece: $1)] ?? 0) }

        func byColor(_ pieces: [Int]) -> [Int] {
            guard hasColors else { return pieces }
            // Stable: equal colours keep the random order.
            return pieces.enumerated().sorted { a, b in
                if PieceColor.sortsBefore(colors[a.element], colors[b.element]) { return true }
                if PieceColor.sortsBefore(colors[b.element], colors[a.element]) { return false }
                return a.offset < b.offset
            }.map(\.element)
        }

        let edges = loose.filter { cut.isEdgePiece($0) }
        let corners = edges.filter { cut.isCornerPiece($0) }
        let sides = byColor(edges.filter { !cut.isCornerPiece($0) })
        let inner = loose.filter { !cut.isEdgePiece($0) }

        var plans: [TableLayout.Plan]
        switch mode {
        case .edgesApart:
            plans = [TableLayout.Plan(title: "Coins et bords", pieces: corners + sides),
                     TableLayout.Plan(title: "Intérieur", pieces: byColor(inner))]
        case .byColor:
            plans = [TableLayout.Plan(title: "Coins et bords", pieces: corners + sides)]
            if hasColors {
                let families = Dictionary(grouping: byColor(inner)) { colors[$0].family }
                for family in ColorFamily.allCases {
                    if let pieces = families[family] {
                        plans.append(TableLayout.Plan(title: family.name, pieces: pieces))
                    }
                }
            } else {
                plans.append(TableLayout.Plan(title: "Intérieur", pieces: inner))
            }
        case .spread:
            plans = [TableLayout.Plan(title: "Pièces", pieces: loose)]
        }

        let area = manual.reduce(Self.defaultTable(for: cut)) { $0.union($1.frame) }
        let firstID = (manual.map(\.id).max() ?? -1) + 1
        let layout = TableLayout.trays(for: plans, below: area, cut: cut, firstID: firstID)
        for (piece, center) in layout.centers {
            placeGroup(groupID(ofPiece: piece), centeredAt: center)
        }
        trays = manual + layout.trays
    }

    /// Lines the given groups up in neat rows, starting at the top-left of
    /// where they are now. Groups of several pieces are left as they are.
    mutating func arrangeGroups(_ ids: [Int]) {
        let loose = ids.filter { groups[$0]?.pieces.count == 1 }
        guard !loose.isEmpty else { return }
        let cell = TableLayout.cellSize(for: cut)
        var minX = CGFloat.infinity, minY = CGFloat.infinity
        for id in loose {
            guard let center = boardCenter(ofGroup: id) else { continue }
            minX = min(minX, center.x)
            minY = min(minY, center.y)
        }
        let columns = max(1, Int((Double(loose.count) * 1.6).squareRoot().rounded(.up)))
        let topLeft = CGPoint(x: minX - cell / 2, y: minY - cell / 2)
        for (id, center) in TableLayout.grid(loose, topLeft: topLeft, columns: columns, cell: cell) {
            placeGroup(id, centeredAt: center)
        }
    }

    /// Forgets the tray labels (the pieces stay where they are).
    mutating func removeTrays() {
        trays = []
    }

    // MARK: Trays made by hand

    /// How many loose pieces lie in a tray right now.
    func pieceCount(in tray: PieceTray) -> Int {
        groups.values.reduce(0) { count, group in
            guard group.pieces.count == 1,
                  tray.frame.contains(group.boardPoint(fromHome: cut.homeCenter(of: group.pieces[0])))
            else { return count }
            return count + 1
        }
    }

    /// The loose pieces lying in a tray (their group ids), to carry along
    /// when the tray is moved.
    func looseGroupIDs(inTray id: Int) -> [Int] {
        guard let tray = trays.first(where: { $0.id == id }) else { return [] }
        return groups.values.filter { group in
            group.pieces.count == 1 && tray.frame.contains(group.boardPoint(fromHome: cut.homeCenter(of: group.pieces[0])))
        }.map(\.id)
    }

    /// Adds an empty tray of `columns × rows` places centred on `center`.
    /// Returns its id.
    @discardableResult
    mutating func addTray(title: String, centeredAt center: CGPoint, columns: Int = 6, rows: Int = 3) -> Int {
        let cell = TableLayout.cellSize(for: cut)
        let size = TableLayout.traySize(columns: columns, rows: rows, cell: cell)
        let id = (trays.map(\.id).max() ?? -1) + 1
        trays.append(PieceTray(id: id, title: title, pieceCount: 0,
                               origin: CGPoint(x: center.x - size.width / 2, y: center.y - size.height / 2),
                               size: size, isManual: true))
        return id
    }

    /// Adds an empty tray of `columns × rows` places in the free spot
    /// nearest to `point`: it covers no piece and no other tray. Returns its id.
    @discardableResult
    mutating func addTray(title: String, near point: CGPoint, columns: Int = 6, rows: Int = 3) -> Int {
        let size = TableLayout.traySize(columns: columns, rows: rows, cell: TableLayout.cellSize(for: cut))
        let center = freeSpot(for: size, near: point)
        return addTray(title: title, centeredAt: center, columns: columns, rows: rows)
    }

    /// The centre of the free rectangle of `size` closest to `point`, with a
    /// small gap around pieces and trays. Searches outward ring by ring on a
    /// grid of one piece place; falls back to under everything on the table.
    func freeSpot(for size: CGSize, near point: CGPoint, maximumRings: Int = 80) -> CGPoint {
        let cell = TableLayout.cellSize(for: cut)
        let gap = cell * 0.25

        // Piece centres sorted into buckets of one cell, for quick lookups.
        struct Bucket: Hashable { var x: Int; var y: Int }
        func bucket(_ value: CGFloat) -> Int { Int((value / cell).rounded(.down)) }
        var buckets: [Bucket: [CGPoint]] = [:]
        for group in groups.values {
            for piece in group.pieces {
                let center = group.boardPoint(fromHome: cut.homeCenter(of: piece))
                buckets[Bucket(x: bucket(center.x), y: bucket(center.y)), default: []].append(center)
            }
        }
        let trayFrames = trays.map(\.frame)

        func isFree(_ center: CGPoint) -> Bool {
            let rect = CGRect(x: center.x - size.width / 2 - gap, y: center.y - size.height / 2 - gap,
                              width: size.width + 2 * gap, height: size.height + 2 * gap)
            if trayFrames.contains(where: { $0.intersects(rect) }) { return false }
            // A piece reaches about half a place around its centre.
            let reach = rect.insetBy(dx: -cell / 2, dy: -cell / 2)
            for x in bucket(reach.minX)...bucket(reach.maxX) {
                for y in bucket(reach.minY)...bucket(reach.maxY) {
                    if let centers = buckets[Bucket(x: x, y: y)], centers.contains(where: { reach.contains($0) }) {
                        return false
                    }
                }
            }
            return true
        }

        for ring in 0...max(0, maximumRings) {
            var best: CGPoint?
            var bestDistance = CGFloat.infinity
            for dx in -ring...ring {
                for dy in -ring...ring where max(abs(dx), abs(dy)) == ring {
                    let candidate = CGPoint(x: point.x + CGFloat(dx) * cell, y: point.y + CGFloat(dy) * cell)
                    let distance = (candidate - point).length
                    if distance < bestDistance, isFree(candidate) {
                        best = candidate
                        bestDistance = distance
                    }
                }
            }
            if let best { return best }
        }
        let bounds = contentBounds
        return CGPoint(x: bounds.minX + size.width / 2, y: bounds.maxY + cell + size.height / 2)
    }

    /// Moves a tray only. Move its pieces with `moveGroup` to carry them along.
    mutating func moveTray(_ id: Int, by delta: CGPoint) {
        guard let index = trays.firstIndex(where: { $0.id == id }) else { return }
        trays[index].origin = trays[index].origin + delta
    }

    mutating func renameTray(_ id: Int, to title: String) {
        guard let index = trays.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { trays[index].title = trimmed }
    }

    /// Removes a tray (its pieces stay where they are).
    mutating func removeTray(_ id: Int) {
        trays.removeAll { $0.id == id }
    }

    /// Puts a tray on top of the others, so it wins when trays overlap.
    mutating func bringTrayToFront(_ id: Int) {
        guard let index = trays.firstIndex(where: { $0.id == id }) else { return }
        trays.append(trays.remove(at: index))
    }

    /// The topmost tray whose title strip covers `point`. The strip is at
    /// least `minimumHeaderHeight` tall (board units) so it stays easy to grab.
    func trayID(headerAt point: CGPoint, minimumHeaderHeight: CGFloat = 0) -> Int? {
        let header = max(TableLayout.headerHeight(cell: TableLayout.cellSize(for: cut)), minimumHeaderHeight)
        return trays.last(where: { tray in
            CGRect(x: tray.origin.x, y: tray.origin.y, width: tray.size.width, height: header).contains(point)
        })?.id
    }

    /// The trays holding the given loose groups right now (by tray id): a
    /// piece belongs to the topmost tray under its centre.
    func trayIDs(holding groupIDs: [Int]) -> Set<Int> {
        Set(groupIDs.compactMap { id in
            guard let group = groups[id], group.pieces.count == 1 else { return nil }
            let center = group.boardPoint(fromHome: cut.homeCenter(of: group.pieces[0]))
            return trays.last(where: { $0.frame.contains(center) })?.id
        })
    }

    /// After a drop: a loose piece let go over a tray slides into the row
    /// where it was dropped, the others making room, so the tray stays tidy
    /// and grows a row when it is full. Returns false when the piece isn't
    /// over a tray.
    @discardableResult
    mutating func dropIntoTray(_ id: Int) -> Bool {
        guard let group = groups[id], group.pieces.count == 1,
              let center = boardCenter(ofGroup: id),
              let tray = trays.last(where: { $0.frame.contains(center) })
        else { return false }
        compactTrays([tray.id], dropped: id)
        return true
    }

    /// Packs the loose pieces of these trays into their first places, in
    /// reading order, and fits each tray's height to its pieces: a tray
    /// shrinks when pieces leave it and grows when it is full. The width is
    /// kept. An emptied tray made by the automatic tidy-up goes away; one
    /// made by hand keeps a single row, ready for new pieces.
    mutating func compactTrays(_ ids: Set<Int>, dropped: Int? = nil) {
        guard !ids.isEmpty else { return }
        let cell = TableLayout.cellSize(for: cut)
        let padding = TableLayout.trayPadding(cell: cell)
        let header = TableLayout.headerHeight(cell: cell)

        // Each loose piece belongs to the topmost tray under its centre.
        var members: [Int: [(group: Int, center: CGPoint)]] = [:]
        for group in groups.values where group.pieces.count == 1 {
            let center = group.boardPoint(fromHome: cut.homeCenter(of: group.pieces[0]))
            if let tray = trays.last(where: { $0.frame.contains(center) }), ids.contains(tray.id) {
                members[tray.id, default: []].append((group.id, center))
            }
        }

        var emptied: Set<Int> = []
        for index in trays.indices where ids.contains(trays[index].id) {
            let tray = trays[index]
            let pieces = members[tray.id] ?? []
            if pieces.isEmpty, !tray.isManual {
                emptied.insert(tray.id)
                continue
            }
            let columns = max(1, Int((tray.size.width - 2 * padding) / cell + 0.001))
            let top = tray.origin.y + header
            func row(_ point: CGPoint) -> Int { max(0, Int(((point.y - top) / cell).rounded(.down))) }
            // Reading order; a piece dropped on another takes its place.
            let ordered = pieces.sorted { a, b in
                let rowA = row(a.center), rowB = row(b.center)
                if rowA != rowB { return rowA < rowB }
                if abs(a.center.x - b.center.x) > 0.5 { return a.center.x < b.center.x }
                if (a.group == dropped) != (b.group == dropped) { return a.group == dropped }
                return a.group < b.group
            }.map(\.group)
            let rows = max(1, (ordered.count + columns - 1) / columns)
            trays[index].size.height = TableLayout.traySize(columns: columns, rows: rows, cell: cell).height
            trays[index].pieceCount = ordered.count
            let topLeft = CGPoint(x: tray.origin.x + padding, y: top)
            for (group, center) in TableLayout.grid(ordered, topLeft: topLeft, columns: columns, cell: cell) {
                placeGroup(group, centeredAt: center)
            }
        }
        trays.removeAll { emptied.contains($0.id) }
    }
}
