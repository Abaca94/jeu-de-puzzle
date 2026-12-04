import PuzzleCore
import PuzzleUI
import SwiftUI
import UniformTypeIdentifiers

/// « Mes parties » : every saved game, to pick one up where it was left.
struct SavedGamesView: View {
    @Bindable var model: PuzzleGameModel
    @Environment(\.dismiss) private var dismiss
    @State private var thumbnails: [UUID: Image] = [:]
    @State private var gameToDelete: GameSummary?
    @State private var isImporting = false

    var body: some View {
        NavigationStack {
            Group {
                if model.savedGames.isEmpty {
                    ContentUnavailableView("Aucune partie enregistrée", systemImage: "tray",
                                           description: Text("Les parties se sauvegardent toutes seules dès qu'on bouge une pièce."))
                } else {
                    List {
                        Section {
                            ForEach(model.savedGames) { game in
                                row(game)
                            }
                        } footer: {
                            Text(storageNote)
                        }
                    }
                }
            }
            .navigationTitle("Mes parties")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isImporting = true
                    } label: {
                        Label("Ouvrir une partie reçue…", systemImage: "square.and.arrow.down")
                    }
                    .labelStyle(.titleAndIcon)
                    .help("Ouvrir un fichier de partie envoyé depuis l'autre appareil (AirDrop, app Fichiers, Téléchargements du Mac)")
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task { await model.refreshSavedGames() }
                    } label: {
                        Label("Actualiser", systemImage: "arrow.clockwise")
                    }
                    .help("Relire la liste (une partie jouée sur l'autre appareil peut mettre quelques secondes à arriver)")
                }
            }
            .confirmationDialog("Supprimer cette partie ?", isPresented: Binding(
                get: { gameToDelete != nil }, set: { if !$0 { gameToDelete = nil } }
            ), presenting: gameToDelete) { game in
                Button("Supprimer « \(game.title) »", role: .destructive) { model.deleteGame(game.id) }
            } message: { _ in
                Text(model.store?.usesICloud == true
                     ? "Elle sera supprimée sur tous vos appareils."
                     : "Elle sera supprimée de cet appareil.")
            }
        }
        .frame(minWidth: 520, minHeight: 440)
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.data, .item]) { result in
            switch result {
            case .success(let url):
                dismiss()
                Task { await model.importGame(from: url) }
            case .failure(let error):
                model.loadError = error.localizedDescription
            }
        }
        .task {
            // Opened by « Ouvrir une partie reçue » : show the file picker
            // once the list is on screen.
            if model.isImportingGame {
                model.isImportingGame = false
                try? await Task.sleep(for: .milliseconds(400))
                isImporting = true
            }
            model.saveNow()
            await model.refreshSavedGames()
            await loadThumbnails()
        }
        .onChange(of: model.savedGames) { _, _ in
            Task { await loadThumbnails() }
        }
    }

    private var storageNote: String {
        model.store?.usesICloud == true
            ? "Enregistrées dans iCloud : une partie commencée sur le Mac se continue sur l'iPad, et inversement."
            : "Enregistrées sur cet appareil. Pour continuer une partie sur l'autre appareil : bouton Envoyer (flèche vers le haut) puis AirDrop, et là-bas « Ouvrir une partie reçue »."
    }

    private func row(_ game: GameSummary) -> some View {
        let isCurrent = game.id == model.gameID
        return HStack(spacing: 14) {
            Button {
                Task {
                    dismiss()
                    await model.resume(game.id)
                }
            } label: {
                HStack(spacing: 14) {
                    ZStack {
                        Rectangle().fill(.quaternary)
                        if let thumbnail = thumbnails[game.id] {
                            thumbnail.resizable().scaledToFill()
                        } else {
                            Image(systemName: "puzzlepiece").foregroundStyle(.secondary)
                        }
                    }
                    .frame(width: 96, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(game.title).font(.headline).lineLimit(1)
                            if isCurrent {
                                Text("sur la table").font(.caption.bold())
                                    .padding(.horizontal, 6).padding(.vertical, 2)
                                    .background(.tint.opacity(0.2), in: Capsule())
                            }
                        }
                        Text(details(game))
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                        Text("Jouée \(game.updatedAt.formatted(.relative(presentation: .named)))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isCurrent)
            .help(isCurrent ? "C'est la partie affichée" : "Reprendre cette partie")

            if let shared = model.sharedGame(game) {
                ShareLink(item: shared, preview: SharePreview(game.title, image: Image(systemName: "puzzlepiece.extension"))) {
                    Label("Envoyer", systemImage: "square.and.arrow.up")
                        .labelStyle(.iconOnly)
                }
                .buttonStyle(.borderless)
                .help("Envoyer cette partie à l'autre appareil (AirDrop) pour la continuer là-bas")
            }

            if !isCurrent {
                Button(role: .destructive) {
                    gameToDelete = game
                } label: {
                    Label("Supprimer", systemImage: "trash")
                        .labelStyle(.iconOnly)
                }
                .buttonStyle(.borderless)
                .help("Supprimer cette partie")
            }
        }
        .padding(.vertical, 2)
    }

    private func details(_ game: GameSummary) -> String {
        let state = game.isComplete ? "terminé" : "\(Int((game.progress * 100).rounded())) % assemblé"
        return "\(game.pieceCount) pièces · \(state) · ⏱ \(GameClock.format(game.elapsed))"
    }

    private func loadThumbnails() async {
        guard let store = model.store else { return }
        for game in model.savedGames where thumbnails[game.id] == nil {
            let id = game.id
            let image = await Task.detached(priority: .utility) { () -> CGImage? in
                guard let data = store.thumbnailData(for: id) else { return nil }
                return SourceImage.decode(data)
            }.value
            if let image { thumbnails[id] = Image(decorative: image, scale: 1) }
        }
    }
}
