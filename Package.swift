// swift-tools-version: 5.10
import PackageDescription

let package = Package(
  name: "AIOff",
  platforms: [.macOS("15.1")],
  products: [.executable(name: "aioff", targets: ["aioff"])],
  targets: [
    .target(name: "UAF", cSettings: [.unsafeFlags(["-fobjc-arc"])]),
    .executableTarget(name: "aioff", dependencies: ["UAF"]),
  ]
)
