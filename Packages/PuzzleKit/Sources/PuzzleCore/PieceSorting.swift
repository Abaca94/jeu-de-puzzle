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
    public static func trays(for plans: [Plan], below area: CGRect, cut: PuzzleCut)
        -> (trays: [PieceTray], centers: [Int: CGPoint]) {
        let cell = cellSize(for: cut)
        let padding = cell * 0.3
        let header = cell * 0.6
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
            let size = CGSize(width: CGFloat(columns) * cell + 2 * padding,
                              height: header + CGFloat(rows) * cell + padding)
            if x > area.minX, x + size.width > area.minX + maxWidth {
                x = area.minX
                y += rowHeight + gap
                rowHeight = 0
            }
            let tray = PieceTray(id: trays.count, title: plan.title, pieceCount: count,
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
        let loose = loosePieces.sorted { (rank[groupID(ofPiece: $0)] ?? 0) < (rank[groupID(ofPiece: $1)] ?? 0) }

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

        let layout = TableLayout.trays(for: plans, below: Self.defaultTable(for: cut), cut: cut)
        for (piece, center) in layout.centers {
            placeGroup(groupID(ofPiece: piece), centeredAt: center)
        }
        trays = layout.trays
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
}
