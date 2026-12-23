// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PuzzleKit",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "PuzzleKit", targets: ["PuzzleCore", "PuzzleUI"]),
    ],
    targets: [
        // Pure model: cutting, piece positions, groups, snapping. No UI, fully unit-tested.
        .target(name: "PuzzleCore"),
        // SwiftUI board, piece rendering and the game model used by the app.
        .target(name: "PuzzleUI", dependencies: ["PuzzleCore"], resources: [.copy("Dessins")]),
        .testTarget(name: "PuzzleCoreTests", dependencies: ["PuzzleCore"]),
        .testTarget(name: "PuzzleUITests", dependencies: ["PuzzleUI", "PuzzleCore"]),
    ]
)
