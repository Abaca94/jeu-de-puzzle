import PhotosUI
import PuzzleCore
import PuzzleUI
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @Bindable var model: PuzzleGameModel
    @State private var isPickingImage = false
    @State private var importError: String?
    @State private var showsReference = true
    /// Width of the corner picture, kept between launches.
    @AppStorage("referenceWidth") private var referenceWidth: Double = 220
    /// Colour of the table and line around pieces, kept between launches.
    @AppStorage(TableBackground.storageKey) private var tableBackground: TableBackground = .default
    @AppStorage(TableBackground.outlineStorageKey) private var outlinesPieces = true
    @State private var referenceWidthAtDragStart: Double?
    @State private var referenceOffset: CGSize = .zero
    @State private var referenceOffsetAtDragStart: CGSize?
    @State private var showsReferenceViewer = false
    @State private var trayName = ""
    @State private var showsGallery = false
    @State private var isPickingPhoto = false
    @State private var pickedPhoto: PhotosPickerItem?
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottomLeading) {
                PuzzleBoardView(model: model)
                    .ignoresSafeArea(edges: .bottom)

                if let state = model.state {
                    progressBadge(state)
                }

                if model.isSelecting || model.hasSelection {
                    selectionBar
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                }

                keyboardShortcuts

                if showsReference, !model.isPreparing, let reference = model.referenceImage {
                    GeometryReader { geometry in
                        referenceView(reference, in: geometry.size)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    }
                }

                if showsReferenceViewer, let reference = model.referenceImage {
                    ReferenceViewer(image: reference, aspectRatio: model.referenceAspectRatio,
                                    startWidth: CGFloat(referenceWidth)) {
                        withAnimation(.snappy) { showsReferenceViewer = false }
                    }
                    .transition(.opacity)
                }

                if model.isPreparing {
                    ProgressView(model.preparingMessage)
                        .padding(24)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if model.state?.isComplete == true {
                    completionBanner
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .alert("Renommer le bac", isPresented: $model.isRenamingTray) {
                TextField("Nom du bac", text: $trayName)
                Button("Renommer") { model.renameSelectedTray(to: trayName) }
                Button("Annuler", role: .cancel) {}
            }
            .onChange(of: model.isRenamingTray) { _, isRenaming in
                if isRenaming { trayName = model.selectedTray?.title ?? "" }
            }
            .navigationTitle("Puzzle")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { toolbar }
        }
        .task {
            await model.startUp()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model.appBecameActive()
            } else {
                model.appWentToBackground()
            }
        }
        .sheet(isPresented: $model.isShowingSavedGames) {
            SavedGamesView(model: model)
        }
        .alert("Partie non ouverte", isPresented: Binding(
            get: { model.loadError != nil }, set: { if !$0 { model.loadError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.loadError ?? "")
        }
        .fileImporter(isPresented: $isPickingImage, allowedContentTypes: [.image]) { result in
            switch result {
            case .success(let url):
                guard let image = SourceImage.load(from: url) else {
                    importError = "Impossible d'ouvrir cette image."
                    return
                }
                let title = url.deletingPathExtension().lastPathComponent
                Task { await model.newGame(with: image, title: title) }
            case .failure(let error):
                importError = error.localizedDescription
            }
        }
        .photosPicker(isPresented: $isPickingPhoto, selection: $pickedPhoto, matching: .images)
        .onChange(of: pickedPhoto) { _, item in
            guard let item else { return }
            pickedPhoto = nil
            Task { await startGame(with: item) }
        }
        .sheet(isPresented: $showsGallery) {
            GalleryView { image, title in
                Task { await model.newGame(with: image, title: title) }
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

    /// Loads a picture from the Photos library and cuts it.
    private func startGame(with item: PhotosPickerItem) async {
        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = SourceImage.load(data: data) else {
                importError = "Impossible d'ouvrir cette photo."
                return
            }
            await model.newGame(with: image, title: "Photo")
        } catch {
            importError = error.localizedDescription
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
                Button("Mes parties…") {
                    model.isShowingSavedGames = true
                }
                if let shared = model.sharedCurrentGame {
                    ShareLink("Envoyer cette partie…", item: shared,
                              preview: SharePreview(model.gameTitle, image: Image(systemName: "puzzlepiece.extension")))
                }
                Button("Ouvrir une partie reçue…") {
                    model.isShowingSavedGames = true
                    model.isImportingGame = true
                }
                Divider()
                Button("Mélanger cette image") {
                    Task { await model.newGame() }
                }
                Button("Galerie d'images…") {
                    showsGallery = true
                }
                Button("Choisir dans Photos…") {
                    isPickingPhoto = true
                }
                Button("Choisir un fichier image…") {
                    isPickingImage = true
                }
            } label: {
                Label("Nouveau puzzle", systemImage: "puzzlepiece.extension")
            }
            .disabled(model.isPreparing)

            sortMenu

            appearanceMenu

            Button {
                model.isSelecting.toggle()
            } label: {
                Label(model.isSelecting ? "Terminer la sélection" : "Sélectionner",
                      systemImage: model.isSelecting ? "checkmark.rectangle.stack.fill" : "rectangle.dashed")
            }
            .keyboardShortcut("s", modifiers: [])
            .help("Mode sélection : glisser pour entourer des pièces, toucher pour en ajouter (S). Sur Mac, ⇧ fait la même chose.")

            Button {
                showsReference.toggle()
            } label: {
                Label(showsReference ? "Masquer le modèle" : "Voir le modèle",
                      systemImage: showsReference ? "photo.fill" : "photo")
            }
            .keyboardShortcut("m", modifiers: [])
            .help("Afficher ou masquer l'image complète (M). ⇧M l'ouvre en grand.")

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

    /// How the table looks: its colour, and a thin line around each piece so
    /// dark pieces stay visible.
    private var appearanceMenu: some View {
        Menu {
            Picker("Couleur du fond", selection: $tableBackground) {
                ForEach(TableBackground.allCases) { background in
                    Label {
                        Text(background.title)
                    } icon: {
                        Image(systemName: "square.fill")
                            .foregroundStyle(background.color)
                    }
                    .tag(background)
                }
            }
            .pickerStyle(.inline)
            Divider()
            Toggle("Liseré autour des pièces", isOn: $outlinesPieces)
        } label: {
            Label("Fond", systemImage: "paintpalette")
        }
        .help("Changer la couleur du plateau, et afficher un fin trait autour des pièces pour mieux voir leur forme.")
    }

    /// Tidying up: trays by edge or colour, showing only some pieces.
    private var sortMenu: some View {
        Menu {
            Section("Ranger les pièces libres dans des bacs") {
                ForEach(SortMode.allCases) { mode in
                    Button(mode.title) { model.arrange(mode) }
                }
            }
            Section("Mes bacs") {
                Button("Nouveau bac") { model.addTray() }
                Button("Renommer le bac…") { model.isRenamingTray = true }
                    .disabled(model.selectedTray == nil)
                Button("Supprimer le bac") { model.removeSelectedTray() }
                    .disabled(model.selectedTray == nil)
            }
            Button("Aligner la sélection") { model.arrangeSelection() }
                .disabled(!model.hasSelection)
            Button("Annuler le rangement") { model.undoArrange() }
                .disabled(model.stateBeforeArranging == nil)
            Button("Effacer les bacs") { model.removeTrays() }
                .disabled(model.state?.trays.isEmpty ?? true)
            Divider()
            Picker("Afficher", selection: $model.filter) {
                ForEach(PieceFilter.allCases) { filter in
                    Text(filter.title).tag(filter)
                }
            }
        } label: {
            Label("Ranger", systemImage: "square.grid.3x3.square")
        }
        // Written out in full so it is easy to spot.
        .labelStyle(.titleAndIcon)
        .disabled(model.state == nil || model.isPreparing)
        .help("Ranger les pièces dans des bacs : bords à part (⌘1), par couleur (⌘2), étalées (⌘3). Aussi dans le menu Pièces.")
    }

    /// Shown while selecting: what is selected and what to do with it.
    private var selectionBar: some View {
        HStack(spacing: 12) {
            Text(model.hasSelection ? "\(model.selection.count) sélectionnée(s)"
                                    : "Glisser pour entourer des pièces")
                .font(.callout.monospacedDigit())
            if model.hasSelection {
                Button("Aligner") { model.arrangeSelection() }
                Button("Désélectionner") { model.clearSelection() }
            } else {
                Button("Tout sélectionner") { model.selectAllLoosePieces() }
            }
            if model.isSelecting {
                Button("Terminé") { model.isSelecting = false }
                    .buttonStyle(.borderedProminent)
            }
        }
        .buttonStyle(.bordered)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.regularMaterial, in: Capsule())
        .padding(16)
    }

    /// Shortcuts without a visible button of their own.
    private var keyboardShortcuts: some View {
        Group {
            Button("Désélectionner") {
                if showsReferenceViewer {
                    withAnimation(.snappy) { showsReferenceViewer = false }
                } else {
                    model.clearSelection()
                }
            }
            .keyboardShortcut(.escape, modifiers: [])
            Button("Modèle en grand") {
                guard model.referenceImage != nil else { return }
                withAnimation(.snappy) { showsReferenceViewer.toggle() }
            }
            .keyboardShortcut("m", modifiers: .shift)
            Button("Changer les pièces affichées") {
                let all = PieceFilter.allCases
                let index = all.firstIndex(of: model.filter) ?? 0
                model.filter = all[(index + 1) % all.count]
            }
            .keyboardShortcut("e", modifiers: [])
        }
        .frame(width: 0, height: 0)
        .opacity(0)
        .accessibilityHidden(true)
    }

    private func progressBadge(_ state: PuzzleState) -> some View {
        HStack(spacing: 10) {
            Text("\(state.cut.pieceCount) pièces · \(Int((state.progress * 100).rounded())) % assemblé")
            // Ticks every second; the stopwatch itself only counts while playing.
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Label(GameClock.format(model.clock.elapsed(at: context.date)), systemImage: "timer")
                    .foregroundStyle(model.clock.isRunning ? .primary : .secondary)
            }
            .help("Temps de jeu. Il s'arrête tout seul après deux minutes sans jouer, quand l'app est en arrière-plan et quand le puzzle est fini.")
        }
            .font(.callout.monospacedDigit())
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.regularMaterial, in: Capsule())
            .padding(16)
    }

    /// The finished picture in a corner, like the box lid.
    /// Drag it to move it, drag the corner handle to resize it,
    /// tap it (or ⇧M) to see it full size with zoom.
    private func referenceView(_ image: Image, in space: CGSize) -> some View {
        let aspect = max(model.referenceAspectRatio, 0.05)
        let margin: CGFloat = 16
        // As large as the board allows, both in width and in height.
        let maxWidth = max(120, min(space.width - 2 * margin, (space.height - 2 * margin) * aspect))
        let width = min(max(CGFloat(referenceWidth), 120), maxWidth)
        let height = width / aspect
        let offset = clampedReferenceOffset(referenceOffset, width: width, height: height,
                                            in: space, margin: margin)

        return image
            .resizable()
            .aspectRatio(aspect, contentMode: .fit)
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.white.opacity(0.6), lineWidth: 1))
            .overlay(alignment: .topLeading) {
                referenceSizeButtons(width: width, maxWidth: maxWidth)
            }
            .overlay(alignment: .bottomLeading) {
                resizeHandle(currentWidth: width, maxWidth: maxWidth, aspect: aspect)
            }
            .shadow(radius: 8)
            .offset(offset)
            .padding(margin)
            .gesture(
                DragGesture(minimumDistance: 4)
                    .onChanged { value in
                        let start = referenceOffsetAtDragStart ?? offset
                        referenceOffsetAtDragStart = start
                        referenceOffset = CGSize(width: start.width + value.translation.width,
                                                 height: start.height + value.translation.height)
                    }
                    .onEnded { _ in
                        referenceOffset = clampedReferenceOffset(referenceOffset, width: width, height: height,
                                                                 in: space, margin: margin)
                        referenceOffsetAtDragStart = nil
                    }
            )
            .onTapGesture {
                // One step bigger at each click; back to small once at the largest.
                withAnimation(.snappy) {
                    referenceWidth = width >= maxWidth - 1 ? 220 : Double(min(width * 1.3, maxWidth))
                }
            }
            .help("Cliquer pour agrandir d'un cran · − et + pour régler · glisser pour déplacer · tirer le coin")
            .accessibilityLabel("Image du puzzle terminé")
    }

    /// − and + change the size by small steps; the last button opens the full-size view.
    private func referenceSizeButtons(width: CGFloat, maxWidth: CGFloat) -> some View {
        HStack(spacing: 2) {
            Button {
                withAnimation(.snappy) { referenceWidth = Double(max(width / 1.3, 120)) }
            } label: {
                Image(systemName: "minus").frame(width: 22, height: 22)
            }
            .disabled(width <= 121)
            .help("Réduire le modèle")
            .accessibilityLabel("Réduire le modèle")

            Button {
                withAnimation(.snappy) { referenceWidth = Double(min(width * 1.3, maxWidth)) }
            } label: {
                Image(systemName: "plus").frame(width: 22, height: 22)
            }
            .disabled(width >= maxWidth - 1)
            .help("Agrandir le modèle")
            .accessibilityLabel("Agrandir le modèle")

            Button {
                withAnimation(.snappy) { showsReferenceViewer = true }
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right").frame(width: 22, height: 22)
            }
            .help("Voir le modèle en plein écran, avec zoom (⇧M)")
            .accessibilityLabel("Voir le modèle en plein écran")
        }
        .font(.caption.bold())
        .buttonStyle(.plain)
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(.regularMaterial, in: Capsule())
        .padding(6)
    }

    /// Bottom-left corner grip: pulling it outwards makes the picture bigger.
    private func resizeHandle(currentWidth: CGFloat, maxWidth: CGFloat, aspect: CGFloat) -> some View {
        Image(systemName: "arrow.down.left.and.arrow.up.right")
            .font(.caption.bold())
            .padding(7)
            .background(.regularMaterial, in: Circle())
            .padding(6)
            .contentShape(Rectangle())
            .highPriorityGesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { value in
                        let start = referenceWidthAtDragStart ?? Double(currentWidth)
                        referenceWidthAtDragStart = start
                        // The picture is pinned by its top-right corner:
                        // left and down make it grow.
                        let growth = max(-value.translation.width, value.translation.height * aspect)
                        referenceWidth = Double(min(max(CGFloat(start) + growth, 120), maxWidth))
                    }
                    .onEnded { _ in referenceWidthAtDragStart = nil }
            )
            .onTapGesture(count: 2) {
                // Double tap on the grip: back to the usual size.
                withAnimation(.snappy) { referenceWidth = 220 }
            }
            .help("Tirer pour agrandir ou réduire · double-clic pour la taille d'origine")
            .accessibilityLabel("Redimensionner le modèle")
    }

    /// Keeps the picture inside the board, whatever its size.
    private func clampedReferenceOffset(_ offset: CGSize, width: CGFloat, height: CGFloat,
                                        in space: CGSize, margin: CGFloat) -> CGSize {
        let maxLeft = max(0, space.width - width - 2 * margin)
        let maxDown = max(0, space.height - height - 2 * margin)
        return CGSize(width: min(0, max(-maxLeft, offset.width)),
                      height: max(0, min(maxDown, offset.height)))
    }

    private var completionBanner: some View {
        VStack(spacing: 12) {
            Text("Bravo !").font(.largeTitle.bold())
            Text("Puzzle de \(model.state?.cut.pieceCount ?? 0) pièces terminé en \(GameClock.format(model.clock.elapsed())).")
            Button("Nouveau puzzle") {
                Task { await model.newGame() }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(32)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
    }
}
