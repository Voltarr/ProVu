// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "ProVu",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "ProVu", targets: ["ProVu"])],
    targets: [
        .executableTarget(
            name: "ProVu",
            path: "Sources/ProVu",
            exclude: ["Resources/Info.plist"],
            linkerSettings: [
                // Embed Info.plist so the bare executable can request mic access (TCC).
                .unsafeFlags(["-Xlinker", "-sectcreate", "-Xlinker", "__TEXT",
                              "-Xlinker", "__info_plist", "-Xlinker", "Sources/ProVu/Resources/Info.plist"])
            ]
        ),
    ]
)
