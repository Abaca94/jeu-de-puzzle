import CoreTransferable
import Foundation
import PuzzleCore
import UniformTypeIdentifiers

/// A saved game ready to be sent to the other device (AirDrop, Files,
/// Messages…). The file is only written when the player actually shares.
public struct SharedGame: Transferable, Sendable {
    public let id: UUID
    public let title: String
    let store: GameStore
    /// Runs first, so the file has the latest moves.
    let prepare: @Sendable () async -> Void

    public static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .data) { game in
            await game.prepare()
            let data = try game.store.archive(game.id)
            let folder = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let url = folder.appendingPathComponent(fileName(for: game.title))
            try data.write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }

    /// "Les Nymphéas.puzzle", without characters that file names can't hold.
    static func fileName(for title: String) -> String {
        let cleaned = title.components(separatedBy: CharacterSet(charactersIn: "/\\:?*\"<>|"))
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (cleaned.isEmpty ? "Partie" : cleaned) + "." + GameStore.archiveExtension
    }
}
