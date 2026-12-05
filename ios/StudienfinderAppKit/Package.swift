// swift-tools-version: 6.0
// App-Bausteine ohne UI: Katalog (signiertes Manifest, Pakete), verschlüsselter Profilspeicher, Kontakt-Vorlage.
// Die Matching-Engine liegt in ../StudienfinderKit (StudienfinderCore).
import PackageDescription

let package = Package(
    name: "StudienfinderAppKit",
    defaultLocalization: "de",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "Catalog", targets: ["Catalog"]),
        .library(name: "ProfileStore", targets: ["ProfileStore"]),
        .library(name: "ContactComposer", targets: ["ContactComposer"]),
    ],
    dependencies: [
        .package(path: "../StudienfinderKit"),
    ],
    targets: [
        .target(name: "Catalog", dependencies: [.product(name: "StudienfinderCore", package: "StudienfinderKit")]),
        .target(name: "ProfileStore", dependencies: [.product(name: "StudienfinderCore", package: "StudienfinderKit")]),
        .target(name: "ContactComposer", dependencies: [.product(name: "StudienfinderCore", package: "StudienfinderKit")]),
        .testTarget(name: "CatalogTests", dependencies: ["Catalog"], resources: [.copy("Fixtures")]),
        .testTarget(name: "ProfileStoreTests", dependencies: ["ProfileStore"]),
        .testTarget(name: "ContactComposerTests", dependencies: ["ContactComposer"]),
    ],
    swiftLanguageModes: [.v6]
)
