import PuzzleUI
import SwiftUI

/// The pictures that come with the app, with a preview of each.
struct GalleryView: View {
    /// Called with the chosen picture.
    let onPick: (PuzzleArtwork) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var previews: [PuzzleArtwork: Image] = [:]

    private let columns = [GridItem(.adaptive(minimum: 220), spacing: 16)]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(PuzzleArtwork.allCases) { artwork in
                        Button {
                            onPick(artwork)
                            dismiss()
                        } label: {
                            card(artwork)
                        }
                        .buttonStyle(.plain)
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
        }
        .frame(minWidth: 560, minHeight: 460)
        .task { await loadPreviews() }
    }

    private func card(_ artwork: PuzzleArtwork) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                Rectangle().fill(.quaternary)
                if let preview = previews[artwork] {
                    preview.resizable().scaledToFill()
                } else {
                    ProgressView()
                }
            }
            .aspectRatio(1.5, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            HStack {
                Text(artwork.title).font(.headline)
                Spacer()
                Text(String(repeating: "★", count: artwork.difficulty)
                     + String(repeating: "☆", count: 5 - artwork.difficulty))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Difficulté \(artwork.difficulty) sur 5")
            }
        }
        .contentShape(Rectangle())
    }

    /// Small versions, drawn in the background one by one.
    private func loadPreviews() async {
        for artwork in PuzzleArtwork.allCases where previews[artwork] == nil {
            let image = await Task.detached(priority: .userInitiated) {
                artwork.image(width: 480, height: 320)
            }.value
            previews[artwork] = Image(decorative: image, scale: 1)
        }
    }
}
