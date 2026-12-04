import PuzzleCore
import SwiftUI

/// The table: draws every piece in one Canvas (fast enough for thousands of
/// pieces) and handles drag, pan, pinch-zoom and tap-to-rotate.
public struct PuzzleBoardView: View {
    private let model: PuzzleGameModel

    @State private var dragKind: DragKind?
    @State private var lastTranslation: CGSize = .zero
    @State private var zoomStart: Camera?

    private enum DragKind { case piece, pan }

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
            // A simple click or tap turns a piece (a drag moves it instead).
            .onTapGesture { location in
                model.rotateGroup(at: location)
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
        .background(Color(red: 0.16, green: 0.2, blue: 0.18))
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

        for group in state.orderedGroups {
            let angle = Angle.degrees(Double(group.rotation) * 90)
            for piece in group.pieces {
                let center = group.boardPoint(fromHome: cut.homeCenter(of: piece))
                guard visible.contains(center) else { continue }
                let screen = camera.toScreen(center)
                var pieceContext = context
                pieceContext.translateBy(x: screen.x, y: screen.y)
                pieceContext.rotate(by: angle)
                pieceContext.scaleBy(x: camera.scale, y: camera.scale)
                pieceContext.draw(model.pieceImages[piece], in: pieceRect)
            }
        }
    }

    // MARK: Gestures

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                // While pinching, the fingers zoom; they don't move pieces.
                guard zoomStart == nil || dragKind != nil else { return }
                if dragKind == nil {
                    dragKind = model.beginDrag(at: value.startLocation) ? .piece : .pan
                    lastTranslation = .zero
                }
                let delta = CGSize(width: value.translation.width - lastTranslation.width,
                                   height: value.translation.height - lastTranslation.height)
                lastTranslation = value.translation
                switch dragKind {
                case .piece: model.drag(by: delta)
                case .pan: model.pan(by: delta)
                case nil: break
                }
            }
            .onEnded { _ in
                if dragKind == .piece { model.endDrag() }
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
