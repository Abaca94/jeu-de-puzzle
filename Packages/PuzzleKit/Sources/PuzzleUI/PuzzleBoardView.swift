import PuzzleCore
import SwiftUI

/// The table: draws every piece in one Canvas (fast enough for thousands of
/// pieces) and handles drag, pan, pinch-zoom and tap-to-rotate.
public struct PuzzleBoardView: View {
    private let model: PuzzleGameModel

    @State private var dragKind: DragKind?
    @State private var lastTranslation: CGSize = .zero
    @State private var zoomStart: Camera?
    @AppStorage(TableBackground.storageKey) private var background: TableBackground = .default
    @AppStorage(TableBackground.outlineStorageKey) private var outlinesPieces = true

    private enum DragKind { case piece, pan, select }

    public init(model: PuzzleGameModel) {
        self.model = model
    }

    public var body: some View {
        GeometryReader { geometry in
            Canvas { context, size in
                draw(in: &context, size: size)
            }
            .contentShape(Rectangle())
            .gesture(dragGesture)
            .simultaneousGesture(zoomGesture)
            // A simple click or tap turns a piece (a drag moves it instead),
            // or selects it in selection mode.
            .onTapGesture { location in
                model.tap(at: location)
            }
            .onContinuousHover { phase in
                switch phase {
                case .active(let location): model.hoverLocation = location
                case .ended: model.hoverLocation = nil
                }
            }
            .onAppear { model.viewSize = geometry.size }
            .onChange(of: geometry.size) { _, newSize in
                model.viewSize = newSize
            }
        }
        .background(background.color)
        .sensoryFeedback(.impact(weight: .light), trigger: model.snapCount)
    }

    // MARK: Drawing

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        guard let state = model.state, state.cut.pieceCount == model.pieceImages.count else { return }
        let camera = model.camera
        let cut = state.cut
        let margin = cut.knobMargin
        let pieceRect = CGRect(x: -cut.pieceSize.width / 2 - margin, y: -cut.pieceSize.height / 2 - margin,
                               width: cut.pieceSize.width + 2 * margin, height: cut.pieceSize.height + 2 * margin)
        // Skip pieces that are off screen.
        let reach = max(pieceRect.width, pieceRect.height)
        let visible = CGRect(origin: camera.toBoard(.zero),
                             size: CGSize(width: size.width / camera.scale, height: size.height / camera.scale))
            .insetBy(dx: -reach, dy: -reach)

        // Where the finished puzzle goes: a faint frame in the free middle.
        let ink = background.ink
        let frameOrigin = camera.toScreen(.zero)
        let frame = CGRect(x: frameOrigin.x, y: frameOrigin.y,
                           width: cut.imageSize.width * camera.scale, height: cut.imageSize.height * camera.scale)
        context.stroke(Path(roundedRect: frame, cornerRadius: 6), with: .color(ink.opacity(background.isLight ? 0.3 : 0.18)),
                       style: StrokeStyle(lineWidth: 1, dash: [8, 6]))

        drawTrays(state, in: &context, camera: camera)

        let filter = model.filter
        let selection = model.selection
        let body = CGRect(x: -cut.pieceSize.width / 2, y: -cut.pieceSize.height / 2,
                          width: cut.pieceSize.width, height: cut.pieceSize.height)
        let outline = Path(roundedRect: body, cornerRadius: min(body.width, body.height) * 0.12)
        // A thin line around each piece so its shape shows even when its
        // colours are close to the table's. Skipped when pieces are tiny on
        // screen: it would only blur them, and cost time on big puzzles.
        let drawsOutlines = outlinesPieces && model.pieceOutlines.count == cut.pieceCount
            && min(cut.pieceSize.width, cut.pieceSize.height) * camera.scale >= 10
        let outlineColor = GraphicsContext.Shading.color(ink.opacity(background.isLight ? 0.55 : 0.6))
        for group in state.orderedGroups {
            let angle = Angle.degrees(Double(group.rotation) * 90)
            let dimmed = !filter.includes(group, in: cut)
            let selected = selection.contains(group.id)
            for piece in group.pieces {
                let center = group.boardPoint(fromHome: cut.homeCenter(of: piece))
                guard visible.contains(center) else { continue }
                let screen = camera.toScreen(center)
                var pieceContext = context
                pieceContext.translateBy(x: screen.x, y: screen.y)
                pieceContext.rotate(by: angle)
                pieceContext.scaleBy(x: camera.scale, y: camera.scale)
                if dimmed { pieceContext.opacity = 0.18 }
                pieceContext.draw(model.pieceImages[piece], in: pieceRect)
                if drawsOutlines {
                    pieceContext.stroke(model.pieceOutlines[piece], with: outlineColor,
                                        lineWidth: 1 / camera.scale)
                }
                if selected {
                    pieceContext.stroke(outline, with: .color(background.highlight.opacity(0.9)),
                                        lineWidth: 2.5 / camera.scale)
                }
            }
        }

        if let rectangle = model.selectionRectangle {
            let path = Path(rectangle)
            context.fill(path, with: .color(background.highlight.opacity(0.08)))
            context.stroke(path, with: .color(background.highlight.opacity(0.8)),
                           style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
        }
    }

    /// The labelled trays where sorted pieces are laid out.
    private func drawTrays(_ state: PuzzleState, in context: inout GraphicsContext, camera: Camera) {
        let ink = background.ink
        let headerHeight = max(TableLayout.headerHeight(cell: TableLayout.cellSize(for: state.cut)) * camera.scale, 28)
        for tray in state.trays {
            let origin = camera.toScreen(tray.origin)
            let rect = CGRect(x: origin.x, y: origin.y,
                              width: tray.size.width * camera.scale, height: tray.size.height * camera.scale)
            let corner = min(14, rect.width * 0.05)
            let shape = Path(roundedRect: rect, cornerRadius: corner)
            let selected = tray.id == model.selectedTrayID
            context.fill(shape, with: .color(ink.opacity(0.05)))
            // The title strip, where the tray is grabbed to move it.
            let strip = Path(roundedRect: CGRect(x: rect.minX, y: rect.minY, width: rect.width,
                                                 height: min(headerHeight, rect.height)), cornerRadius: corner)
            context.fill(strip, with: .color(ink.opacity(tray.isManual ? 0.12 : 0.06)))
            context.stroke(shape, with: .color(selected ? background.highlight.opacity(0.9) : ink.opacity(0.25)),
                           lineWidth: selected ? 2 : 1)
            // Labels stay readable at any zoom, but vanish when trays get tiny.
            guard rect.width > 90 else { continue }
            let label = Text("\(tray.title) · \(state.pieceCount(in: tray))")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(ink.opacity(0.75))
            context.draw(label, at: CGPoint(x: rect.minX + 10, y: rect.minY + min(headerHeight, rect.height) / 2),
                         anchor: .leading)
        }
    }

    // MARK: Gestures

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                // While pinching, the fingers zoom; they don't move pieces.
                guard zoomStart == nil || dragKind != nil else { return }
                if dragKind == nil {
                    if model.beginDrag(at: value.startLocation) {
                        dragKind = .piece
                    } else if model.selectsInsteadOfPanning {
                        dragKind = .select
                        model.beginSelection(at: value.startLocation)
                    } else {
                        dragKind = .pan
                    }
                    lastTranslation = .zero
                }
                let delta = CGSize(width: value.translation.width - lastTranslation.width,
                                   height: value.translation.height - lastTranslation.height)
                lastTranslation = value.translation
                switch dragKind {
                case .piece: model.drag(by: delta)
                case .pan: model.pan(by: delta)
                case .select: model.updateSelection(to: value.location)
                case nil: break
                }
            }
            .onEnded { _ in
                switch dragKind {
                case .piece: model.endDrag()
                case .select: model.endSelection()
                default: break
                }
                dragKind = nil
            }
    }

    private var zoomGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let start = zoomStart ?? model.camera
                zoomStart = start
                model.camera = start.zoomed(by: value.magnification, around: value.startLocation)
            }
            .onEnded { _ in zoomStart = nil }
    }
}
