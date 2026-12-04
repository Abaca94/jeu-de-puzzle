import PuzzleCore
import PuzzleUI
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @State private var model = PuzzleGameModel()
    @State private var isPickingImage = false
    @State private var importError: String?
    @State private var showsReference = true
    @State private var referenceIsLarge = false

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottomLeading) {
                PuzzleBoardView(model: model)
                    .ignoresSafeArea(edges: .bottom)

                if let state = model.state {
                    progressBadge(state)
                }

                if showsReference, !model.isPreparing, let reference = model.referenceImage {
                    referenceView(reference)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                }

                if model.isPreparing {
                    ProgressView("Découpe du puzzle…")
                        .padding(24)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if model.state?.isComplete == true {
                    completionBanner
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .navigationTitle("Puzzle")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { toolbar }
        }
        .task {
            if model.state == nil { await model.newGame() }
        }
        .fileImporter(isPresented: $isPickingImage, allowedContentTypes: [.image]) { result in
            switch result {
            case .success(let url):
                guard let image = SourceImage.load(from: url) else {
                    importError = "Impossible d'ouvrir cette image."
                    return
                }
                Task { await model.newGame(with: image) }
            case .failure(let error):
                importError = error.localizedDescription
            }
        }
        .alert("Image non chargée", isPresented: Binding(
            get: { importError != nil }, set: { if !$0 { importError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(importError ?? "")
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Menu {
                Picker("Nombre de pièces", selection: $model.pieceCount) {
                    ForEach(PuzzleGameModel.pieceCountChoices, id: \.self) { count in
                        Text("\(count) pièces").tag(count)
                    }
                }
                Toggle("Pièces tournées (prochain puzzle)", isOn: $model.allowsRotation)
                Divider()
                Button("Mélanger cette image") {
                    Task { await model.newGame() }
                }
                Button("Choisir une image…") {
                    isPickingImage = true
                }
            } label: {
                Label("Nouveau puzzle", systemImage: "puzzlepiece.extension")
            }
            .disabled(model.isPreparing)

            Button {
                showsReference.toggle()
            } label: {
                Label(showsReference ? "Masquer le modèle" : "Voir le modèle",
                      systemImage: showsReference ? "photo.fill" : "photo")
            }
            .keyboardShortcut("m", modifiers: [])
            .help("Afficher ou masquer l'image complète (M)")

            Button {
                model.rotateCurrentPiece()
            } label: {
                Label("Tourner la pièce", systemImage: "rotate.right")
            }
            .keyboardShortcut("r", modifiers: [])
            .disabled(!model.canRotate)
            .help("Tourner la pièce sous le pointeur, ou la dernière touchée (R, ⇧R dans l'autre sens)")

            Button {
                model.rotateCurrentPiece(clockwise: false)
            } label: {
                Label("Tourner dans l'autre sens", systemImage: "rotate.left")
            }
            .keyboardShortcut("r", modifiers: .shift)
            .disabled(!model.canRotate)

            Button {
                model.zoom(by: 1 / 1.25)
            } label: {
                Label("Dézoomer", systemImage: "minus.magnifyingglass")
            }
            .keyboardShortcut("-", modifiers: .command)

            Button {
                model.zoom(by: 1.25)
            } label: {
                Label("Zoomer", systemImage: "plus.magnifyingglass")
            }
            .keyboardShortcut("+", modifiers: .command)

            Button {
                model.fitToTable()
            } label: {
                Label("Tout voir", systemImage: "arrow.up.left.and.down.right.magnifyingglass")
            }
            .keyboardShortcut("0", modifiers: .command)
        }
    }

    private func progressBadge(_ state: PuzzleState) -> some View {
        Text("\(state.cut.pieceCount) pièces · \(Int((state.progress * 100).rounded())) % assemblé")
            .font(.callout.monospacedDigit())
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.regularMaterial, in: Capsule())
            .padding(16)
    }

    /// The finished picture in a corner, like the box lid. Tap to enlarge.
    private func referenceView(_ image: Image) -> some View {
        let width: CGFloat = referenceIsLarge ? 520 : 220
        return image
            .resizable()
            .aspectRatio(model.referenceAspectRatio, contentMode: .fit)
            .frame(width: width)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.white.opacity(0.6), lineWidth: 1))
            .shadow(radius: 8)
            .padding(16)
            .onTapGesture {
                withAnimation(.snappy) { referenceIsLarge.toggle() }
            }
            .help("Cliquer pour agrandir ou réduire")
            .accessibilityLabel("Image du puzzle terminé")
    }

    private var completionBanner: some View {
        VStack(spacing: 12) {
            Text("Bravo !").font(.largeTitle.bold())
            Text("Puzzle de \(model.state?.cut.pieceCount ?? 0) pièces terminé.")
            Button("Nouveau puzzle") {
                Task { await model.newGame() }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(32)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
    }
}
