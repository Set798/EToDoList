// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "EToDoList",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "EToDoListCore", targets: ["EToDoListCore"]),
        .executable(name: "EToDoList", targets: ["EToDoList"]),
    ],
    targets: [
        .target(name: "EToDoListCore"),
        .executableTarget(name: "EToDoList", dependencies: ["EToDoListCore"]),
        .testTarget(name: "EToDoListTests", dependencies: ["EToDoListCore"]),
    ]
)
