// swift-tools-version: 6.0
// Matching-Kern der Studienfinder-App: Portierung von backend/studienfinder/matching/engine.py.
// Abgesichert durch die gemeinsame Konformitätssuite (conformance/*.json, `swift run core-cli conformance`).
import PackageDescription

let package = Package(
    name: "StudienfinderKit",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "StudienfinderCore", targets: ["StudienfinderCore"]),
        .library(name: "StudienfinderConformance", targets: ["StudienfinderConformance"]),
        .executable(name: "core-cli", targets: ["core-cli"]),
    ],
    targets: [
        // Engine, Datenmodell (Profil, Studienpaket), Terminologie. Nur Foundation.
        .target(name: "StudienfinderCore"),
        // Konformitätsläufer (Python ↔ Swift); von core-cli und den Tests genutzt, nicht Teil der App.
        .target(name: "StudienfinderConformance", dependencies: ["StudienfinderCore"]),
        .executableTarget(name: "core-cli", dependencies: ["StudienfinderCore", "StudienfinderConformance"]),
        .testTarget(name: "StudienfinderCoreTests", dependencies: ["StudienfinderCore", "StudienfinderConformance"]),
    ],
    swiftLanguageModes: [.v6]
)
