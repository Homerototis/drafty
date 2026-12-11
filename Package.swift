// swift-tools-version: 5.9
import PackageDescription

// DraftyCore es el contrato compartido: solo usa Foundation y compila en
// cualquier plataforma. La app SwiftUI solo existe en macOS.

var products: [Product] = [
    .library(name: "DraftyCore", targets: ["DraftyCore"]),
    .executable(name: "DraftyEditorial", targets: ["DraftyEditorial"]),
]

var targets: [Target] = [
    .target(name: "DraftyCore"),
    .executableTarget(name: "DraftyEditorial", dependencies: ["DraftyCore"], resources: [.copy("Documento.typ")]),
    .testTarget(name: "DraftyCoreTests", dependencies: ["DraftyCore"]),
]

#if os(macOS)
products.append(.executable(name: "Drafty", targets: ["Drafty"]))
targets.append(.executableTarget(name: "Drafty", dependencies: ["DraftyCore"]))
#endif

let package = Package(
    name: "Drafty",
    platforms: [.macOS(.v14)],
    products: products,
    targets: targets
)
