// swift-tools-version: 6.0
//  Baut die Matching-Engine der App als WebAssembly-Modul für den Browser.
//  StudienfinderWeb ist das auszuliefernde Modul, StudienfinderWebSuite prüft dieselbe Engine mit der Konformitätssuite.

import PackageDescription

/// Modul ohne eigenes Hauptprogramm („reactor“): JavaScript ruft die exportierten Funktionen auf.
let browserModule: [LinkerSetting] = [
    .unsafeFlags([
        "-Xclang-linker", "-mexec-model=reactor",
        "-Xlinker", "-z", "-Xlinker", "stack-size=1048576",
    ], .when(platforms: [.wasi]))
]

let package = Package(
    name: "StudienfinderWeb",
    platforms: [.macOS(.v15)],
    dependencies: [.package(path: "../../ios/StudienfinderKit")],
    targets: [
        .target(name: "WasmBridge"),
        .executableTarget(
            name: "StudienfinderWeb",
            dependencies: ["WasmBridge", .product(name: "StudienfinderCore", package: "StudienfinderKit")],
            linkerSettings: browserModule
        ),
        .executableTarget(
            name: "StudienfinderWebSuite",
            dependencies: [
                "WasmBridge",
                .product(name: "StudienfinderCore", package: "StudienfinderKit"),
                .product(name: "StudienfinderConformance", package: "StudienfinderKit"),
            ],
            linkerSettings: browserModule
        ),
    ],
    swiftLanguageModes: [.v6]
)
