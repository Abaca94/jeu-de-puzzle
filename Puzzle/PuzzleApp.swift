#if os(macOS)
import AppKit
#endif
import PuzzleCore
import PuzzleUI
import SwiftUI

@main
struct PuzzleApp: App {
    @State private var model = PuzzleGameModel()

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
                #if os(macOS)
                // Quitting with ⌘Q: save before the app closes.
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
                    model.appWentToBackground()
                }
                #endif
        }
        #if os(macOS)
        .defaultSize(width: 1280, height: 860)
        #endif
        .commands {
            CommandGroup(after: .newItem) {
                Button("Mes parties…") { model.isShowingSavedGames = true }
                    .keyboardShortcut("o")
                Button("Ouvrir une partie reçue…") {
                    model.isShowingSavedGames = true
                    model.isImportingGame = true
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])
            }
            PieceCommands(model: model)
        }
    }
}

/// The « Pièces » menu in the menu bar (and in the iPad keyboard shortcut
/// list): every way of tidying up, with its shortcut, easy to find.
struct PieceCommands: Commands {
    @Bindable var model: PuzzleGameModel
    @AppStorage(TableBackground.storageKey) private var tableBackground: TableBackground = .default
    @AppStorage(TableBackground.outlineStorageKey) private var outlinesPieces = true

    var body: some Commands {
        CommandMenu("Pièces") {
            Section("Ranger les pièces libres dans des bacs") {
                Button("Séparer les bords") { model.arrange(.edgesApart) }
                    .keyboardShortcut("1")
                Button("Classer par couleur") { model.arrange(.byColor) }
                    .keyboardShortcut("2")
                Button("Étaler sans trier") { model.arrange(.spread) }
                    .keyboardShortcut("3")
            }
            .disabled(model.state == nil || model.isPreparing)

            Section("Mes bacs") {
                Button("Nouveau bac") { model.addTray() }
                    .keyboardShortcut("b")
                    .disabled(model.state == nil)
                Button("Renommer le bac…") { model.isRenamingTray = true }
                    .disabled(model.selectedTray == nil)
                Button("Supprimer le bac") { model.removeSelectedTray() }
                    .disabled(model.selectedTray == nil)
            }

            Divider()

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

            Divider()

            Picker("Couleur du fond", selection: $tableBackground) {
                ForEach(TableBackground.allCases) { background in
                    Text(background.title).tag(background)
                }
            }
            Toggle("Liseré autour des pièces", isOn: $outlinesPieces)

            Divider()

            Button(model.isSelecting ? "Terminer la sélection" : "Mode sélection") {
                model.isSelecting.toggle()
            }
            Button("Tout sélectionner") { model.selectAllLoosePieces() }
                .disabled(model.state == nil)
            Button("Aligner la sélection") { model.arrangeSelection() }
                .keyboardShortcut("l")
                .disabled(!model.hasSelection)
            Button("Désélectionner") { model.clearSelection() }
                .disabled(!model.hasSelection)
        }
    }
}
