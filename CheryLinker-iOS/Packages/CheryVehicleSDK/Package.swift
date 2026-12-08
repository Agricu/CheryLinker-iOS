// swift-tools-version: 5.9
// 本地引入的上游 Swift 包 chery-cloud-sdk/apple（v0.15.2），去掉 testTarget 以便随 App 工程离线构建。
import PackageDescription

let package = Package(
  name: "CheryVehicleSDK",
  platforms: [.iOS(.v15), .macOS(.v12), .watchOS(.v8)],
  products: [.library(name: "CheryVehicleSDK", targets: ["CheryVehicleSDK"])],
  targets: [
    .target(
      name: "CheryVehicleSDK",
      resources: [.copy("protocol_defaults.json"), .copy("stsp_defaults.json"), .copy("control_catalog.json")]
    ),
  ]
)
