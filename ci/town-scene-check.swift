// Foundation-only contract check with SlapPeach-backpack/peach-town/example.json.
// Keep this file outside the app target. See peach-town/README.md in the backend.
import Foundation

@main
enum TownSceneCheck {
    static func main() throws {
        let decoder = JSONDecoder()
        let data = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
        let scene = try decoder.decode(TownScene.self, from: data)
        let expiry = Date(timeIntervalSince1970: Double(scene.expiresAtMs) / 1000)
        let now = expiry.addingTimeInterval(-60)
        for value in [#"{"version":1,"available":false}"#, #"{"version":1,"available":true}"#,
                      #"{"version":1,"available":true,"sceneVersion":2}"#, #""invalid""#] {
            let town = try decoder.decode(TownCapability.self, from: Data(value.utf8))
            precondition(town.sceneFields(placeRef: scene.placeRef) == nil)
        }
        let value = #"{"version":1,"available":true,"sceneVersion":1}"#
        let town = try decoder.decode(TownCapability.self, from: Data(value.utf8))
        precondition(town.sceneFields(placeRef: scene.placeRef)?["sceneVersion"] as? Int == 1)
        precondition(town.sceneFields(placeRef: "invalid") == nil)
        precondition(TownCamera(scene: scene, placeRef: "pt_demo_cafe_000002", now: now) == nil)
        guard var camera = TownCamera(scene: scene, placeRef: scene.placeRef, now: now) else {
            fatalError("Expected an active scene")
        }
        camera.pan(x: 5.25, y: 10, zoom: 1.75)
        let overview = TownCamera.Projection.orthographic(x: 5.25, y: 10, zoom: 1.75)
        camera.focus("fountain")
        precondition(camera.frame(at: now)?.camera == overview)
        camera.focus("cafe")
        precondition(camera.frame(at: now)?.camera == .perspective(target: scene.nodes[1]))
        precondition(scene.nodes[1].position == SIMD3<Double>(3, 0.45, 7))
        precondition(abs(scene.nodes[1].yawRadians + .pi / 2) < 1e-9)
        camera.pan(x: 0, y: 0, zoom: 3)
        camera.back()
        precondition(camera.frame(at: now)?.camera == overview)
        precondition(camera.frame(at: expiry) == nil)
    }
}
