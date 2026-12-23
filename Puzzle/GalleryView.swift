import CoreGraphics
import PuzzleUI
import SwiftUI

/// The pictures to choose from: drawn by the app, and works and photos from
/// open collections (downloaded the first time).
struct GalleryView: View {
    /// Called with the chosen picture, full size, and its title.
    let onPick: (CGImage, String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var previews: [String: Image] = [:]
    @State private var loading: String?
    @State private var errorMessage: String?
    /// Previews that couldn't be downloaded.
    @State private var unavailable: Set<String> = []
    /// Author and licence of the downloaded Commons pictures.
    @State private var credits: [String: String] = [:]

    private let columns = [GridItem(.adaptive(minimum: 220), spacing: 16)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    section("Lieux célèbres en 3D", footer: "Images de synthèse originales, toujours disponibles, même sans Internet. " + DrawnScene.credits) {
                        sceneCards(.render)
                    }
                    section("Croquis", footer: "Les mêmes lieux au crayon gris et au lavis sépia. Sans couleurs pour trier les pièces, ils sont plus difficiles.") {
                        sceneCards(.sketch)
                    }
                    section("Tableaux de musées", footer: "Téléchargés une fois, puis gardés sur l'appareil.") {
                        museumCards(.paintings)
                    }
                    section("Monuments", footer: MuseumArtwork.credit + ".") {
                        museumCards(.monuments)
                    }
                    section("Paysages", footer: "Photos libres de Wikimedia Commons, dont l'auteur et la licence s'affichent sous chaque image.") {
                        museumCards(.landscapes)
                    }
                    section("Œuvres anonymes", footer: "Tapisseries, paravents et tapis du Met, d'auteurs inconnus, dans le domaine public.") {
                        museumCards(.anonymous)
                    }
                    section("Espace", footer: "Photos de la NASA et de l'ESA en très haute définition, via Wikimedia Commons.") {
                        museumCards(.space)
                    }
                    section("Nus dans l'art", footer: "Peintures et photographies d'atelier des années 1850, du Met, dans le domaine public.") {
                        museumCards(.nudes)
                    }
                    section("Croquis de nus", footer: "Dessins et gravures de maîtres du XVIIe au XIXe siècle, du Met, dans le domaine public.") {
                        museumCards(.nudeSketches)
                    }
                    section("Images dessinées par l'app", footer: "Toujours disponibles, même sans Internet.") {
                        ForEach(PuzzleArtwork.allCases) { artwork in
                            card(key: artwork.rawValue, title: artwork.title, subtitle: nil,
                                 difficulty: artwork.difficulty) {
                                await pick(artwork.rawValue, title: artwork.title) {
                                    await Task.detached(priority: .userInitiated) { artwork.image() }.value
                                }
                            }
                        }
                    }
                }
                .padding(20)
            }
            .navigationTitle("Galerie")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
            .alert("Image indisponible", isPresented: Binding(
                get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .frame(minWidth: 560, minHeight: 480)
        .task { await loadPreviews() }
    }

    private func key(_ artwork: MuseumArtwork) -> String { artwork.id }

    private func sceneCards(_ style: DrawnScene.Style) -> some View {
        ForEach(DrawnScene.allCases) { scene in
            card(key: scene.key(style), title: scene.title(style), subtitle: nil, difficulty: scene.difficulty(style)) {
                await pick(scene.key(style), title: scene.title(style)) {
                    guard let image = await Task.detached(priority: .userInitiated, operation: { scene.image(style) }).value
                    else { throw MuseumError.noImage }
                    return image
                }
            }
        }
    }

    private func museumCards(_ theme: MuseumArtwork.Theme) -> some View {
        ForEach(MuseumArtwork.all(theme)) { artwork in
            card(key: key(artwork), title: artwork.title, subtitle: artwork.artist + " · " + artwork.sourceName,
                 credit: credits[key(artwork)], difficulty: artwork.difficulty) {
                await pick(key(artwork), title: artwork.title) { try await MuseumLibrary.image(for: artwork) }
            }
        }
    }

    private func section<Content: View>(_ title: String, footer: String,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.title3.bold())
            LazyVGrid(columns: columns, spacing: 16, content: content)
            Text(footer).font(.caption).foregroundStyle(.secondary)
        }
    }

    private func card(key: String, title: String, subtitle: String?, credit: String? = nil, difficulty: Int,
                      action: @escaping () async -> Void) -> some View {
        Button {
            Task { await action() }
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                ZStack {
                    Rectangle().fill(.quaternary)
                    if let preview = previews[key] {
                        preview.resizable().scaledToFill()
                    } else if unavailable.contains(key) {
                        VStack(spacing: 6) {
                            Image(systemName: "wifi.exclamationmark").font(.title)
                            Text("Aperçu indisponible\nToucher pour réessayer")
                                .font(.caption)
                                .multilineTextAlignment(.center)
                        }
                        .foregroundStyle(.secondary)
                    } else {
                        ProgressView()
                    }
                    if loading == key {
                        Rectangle().fill(.black.opacity(0.35))
                        ProgressView().tint(.white)
                    }
                }
                .aspectRatio(1.5, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                HStack(alignment: .firstTextBaseline) {
                    Text(title).font(.headline).lineLimit(1)
                    Spacer()
                    Text(String(repeating: "★", count: difficulty) + String(repeating: "☆", count: 5 - difficulty))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Difficulté \(difficulty) sur 5")
                }
                if let subtitle {
                    Text(subtitle).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                }
                if let credit {
                    Text(credit).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(loading != nil)
    }

    /// Gets the full picture (maybe downloading it), then starts the puzzle.
    private func pick(_ key: String, title: String, image: () async throws -> CGImage) async {
        loading = key
        defer { loading = nil }
        do {
            let picture = try await image()
            unavailable.remove(key)
            onPick(picture, title)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Small versions: drawn here for the app's pictures, downloaded for the
    /// paintings (a missing connection just leaves a placeholder).
    private func loadPreviews() async {
        for style in DrawnScene.Style.allCases {
            for scene in DrawnScene.allCases where previews[scene.key(style)] == nil {
                let key = scene.key(style)
                let image = await Task.detached(priority: .userInitiated) { scene.image(style, maxPixelSize: 600) }.value
                if let image { previews[key] = Image(decorative: image, scale: 1) } else { unavailable.insert(key) }
            }
        }
        for artwork in PuzzleArtwork.allCases where previews[artwork.rawValue] == nil {
            let image = await Task.detached(priority: .userInitiated) {
                artwork.image(width: 480, height: 320)
            }.value
            previews[artwork.rawValue] = Image(decorative: image, scale: 1)
        }
        await withTaskGroup(of: (String, CGImage?).self) { group in
            // A few at a time: the sources refuse clients that ask for everything at once.
            var waiting = MuseumArtwork.all.filter { previews[key($0)] == nil }[...]
            for artwork in waiting.prefix(4) {
                let name = key(artwork)
                group.addTask { (name, try? await MuseumLibrary.preview(for: artwork)) }
            }
            waiting = waiting.dropFirst(4)
            while let (name, image) = await group.next() {
                if let artwork = waiting.popFirst() {
                    let next = key(artwork)
                    group.addTask { (next, try? await MuseumLibrary.preview(for: artwork)) }
                }
                if let image {
                    previews[name] = Image(decorative: image, scale: 1)
                    if let artwork = MuseumArtwork.all.first(where: { $0.id == name }),
                       let credit = MuseumLibrary.credit(for: artwork) {
                        credits[name] = credit
                    }
                } else {
                    unavailable.insert(name)
                }
            }
        }
    }
}
