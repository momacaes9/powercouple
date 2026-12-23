// swift-tools-version:5.10
// The math and rules of PowerCouple, with no UI. `swift test` runs on a Mac (or Linux) without Xcode.
import PackageDescription
let package = Package(
  name: "PowerCoupleCore",
  platforms: [.iOS(.v17), .macOS(.v14)],
  products: [.library(name: "PowerCoupleCore", targets: ["PowerCoupleCore"])],
  targets: [
    .target(name: "PowerCoupleCore"),
    .testTarget(name: "PowerCoupleCoreTests", dependencies: ["PowerCoupleCore"]),
  ]
)
