import SwiftUI

/// The finished picture over the whole board, to study details.
/// Pinch (or trackpad pinch on Mac), the + and − buttons or keys zoom,
/// from a fifth of the screen up to ten times;
/// drag to look around; double tap zooms in or back out.
struct ReferenceViewer: View {
    let image: Image
    let aspectRatio: CGFloat
    /// Width of the corner picture: the big view opens a little larger
    /// than it, not straight at full screen.
    var startWidth: CGFloat = 220
    let close: () -> Void

    @State private var scale: CGFloat = 1
    @State private var hasSetStartScale = false
    @State private var offset: CGSize = .zero
    @GestureState private var pinch: CGFloat = 1
    @GestureState private var pan: CGSize = .zero

    private static let maxScale: CGFloat = 10
    private static let minScale: CGFloat = 0.2

    var body: some View {
        GeometryReader { geometry in
            let fitted = fittedSize(in: geometry.size)
            let liveScale = min(max(scale * pinch, Self.minScale), Self.maxScale)
            let liveOffset = clamped(CGSize(width: offset.width + pan.width,
                                            height: offset.height + pan.height),
                                     scale: liveScale, fitted: fitted, space: geometry.size)
            ZStack {
                Rectangle()
                    .fill(.black.opacity(0.85))
                    .contentShape(Rectangle())
                    .onTapGesture(perform: close)

                image
                    .resizable()
                    .aspectRatio(aspectRatio, contentMode: .fit)
                    .frame(width: fitted.width, height: fitted.height)
                    .scaleEffect(liveScale)
                    .offset(liveOffset)
                    .gesture(
                        MagnifyGesture()
                            .updating($pinch) { value, state, _ in state = value.magnification }
                            .onEnded { value in
                                setScale(scale * value.magnification, fitted: fitted, space: geometry.size)
                            }
                            .simultaneously(with:
                                DragGesture()
                                    .updating($pan) { value, state, _ in state = value.translation }
                                    .onEnded { value in
                                        offset = clamped(CGSize(width: offset.width + value.translation.width,
                                                                height: offset.height + value.translation.height),
                                                         scale: scale, fitted: fitted, space: geometry.size)
                                    }
                            )
                    )
                    .onTapGesture(count: 2) {
                        withAnimation(.snappy) {
                            setScale(scale > 1.01 ? 1 : scale * 2, fitted: fitted, space: geometry.size)
                        }
                    }
                    .accessibilityLabel("Image du puzzle terminé, en grand")

                controls(fitted: fitted, space: geometry.size)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .onAppear {
                guard !hasSetStartScale, fitted.width > 0 else { return }
                hasSetStartScale = true
                // About one and a half times the corner picture, never more than the screen.
                scale = min(max(startWidth * 1.5 / fitted.width, Self.minScale), 1)
            }
        }
        .ignoresSafeArea()
    }

    private func controls(fitted: CGSize, space: CGSize) -> some View {
        HStack(spacing: 12) {
            Button {
                withAnimation(.snappy) { setScale(scale / 1.5, fitted: fitted, space: space) }
            } label: {
                Label("Réduire", systemImage: "minus.magnifyingglass")
            }
            .keyboardShortcut("-", modifiers: [])
            .disabled(scale <= Self.minScale + 0.001)

            Text("\(Int((scale * 100).rounded())) %")
                .help("100 % = image ajustée à l'écran")
                .font(.callout.monospacedDigit())
                .frame(minWidth: 54)

            Button {
                withAnimation(.snappy) { setScale(scale * 1.5, fitted: fitted, space: space) }
            } label: {
                Label("Agrandir", systemImage: "plus.magnifyingglass")
            }
            .keyboardShortcut("+", modifiers: [])
            .disabled(scale >= Self.maxScale)

            Button {
                withAnimation(.snappy) { setScale(1, fitted: fitted, space: space) }
            } label: {
                Label("Ajuster à l'écran", systemImage: "arrow.down.right.and.arrow.up.left")
            }
            .keyboardShortcut("0", modifiers: [])

            Divider().frame(height: 20)

            Button(action: close) {
                Label("Fermer", systemImage: "xmark")
            }
            .help("Fermer (Échap ou ⇧M)")
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.bordered)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.regularMaterial, in: Capsule())
        .padding(.top, 70)
    }

    /// The picture fitted inside the screen, with a margin.
    private func fittedSize(in space: CGSize) -> CGSize {
        let aspect = max(aspectRatio, 0.05)
        let available = CGSize(width: max(space.width - 48, 50), height: max(space.height - 140, 50))
        let width = min(available.width, available.height * aspect)
        return CGSize(width: width, height: width / aspect)
    }

    private func setScale(_ newScale: CGFloat, fitted: CGSize, space: CGSize) {
        scale = min(max(newScale, Self.minScale), Self.maxScale)
        offset = clamped(offset, scale: scale, fitted: fitted, space: space)
    }

    /// Stops the picture from being dragged out of sight.
    private func clamped(_ offset: CGSize, scale: CGFloat, fitted: CGSize, space: CGSize) -> CGSize {
        let limitX = max(0, (fitted.width * scale - space.width) / 2 + 40)
        let limitY = max(0, (fitted.height * scale - space.height) / 2 + 40)
        guard scale > 1 else { return .zero }
        return CGSize(width: min(limitX, max(-limitX, offset.width)),
                      height: min(limitY, max(-limitY, offset.height)))
    }
}
