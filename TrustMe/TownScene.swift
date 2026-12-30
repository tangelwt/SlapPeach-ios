import Foundation

// See SlapPeach-backpack/peach-town/README.md. Optional features must not
// prevent the rest of an M ass response from decoding on older clients.
struct TownCapability: Decodable {
    private enum CodingKeys: String, CodingKey { case version, available, sceneVersion, preview }
    let supportsScenes: Bool
    let islandPreview: Bool

    init(from decoder: Decoder) throws {
        guard let fields = try? decoder.container(keyedBy: CodingKeys.self) else {
            supportsScenes = false
            islandPreview = false
            return
        }
        let version = try? fields.decode(Int.self, forKey: .version)
        let available = try? fields.decode(Bool.self, forKey: .available)
        let sceneVersion = try? fields.decode(Int.self, forKey: .sceneVersion)
        supportsScenes = available == true && version == 1 && sceneVersion == 1
        islandPreview = supportsScenes && (try? fields.decode(Bool.self, forKey: .preview)) == true
    }

    static func validReference(_ value: String) -> Bool {
        value.range(of: #"\Apt_[A-Za-z0-9_-]{16,64}\z"#, options: .regularExpression) != nil
    }

    func sceneFields(placeRef: String) -> [String: Any]? {
        guard supportsScenes, Self.validReference(placeRef) else { return nil }
        return ["townVersion": 1, "sceneVersion": 1, "placeRef": placeRef]
    }
}

// Only visual data. Resolve asset IDs through the local catalog, never a URL.
struct TownScene: Codable {
    struct Node: Codable, Equatable {
        let id, assetId: String
        let x, y, elevationCm, rotation: Int
        let focusable: Bool

        // One metre per cell, +Y up, north = -Z, clockwise from north.
        var position: SIMD3<Double> { SIMD3(Double(x), Double(elevationCm) / 100, Double(y)) }
        var yawRadians: Double { -Double(rotation) * .pi / 180 }
    }

    let townVersion, sceneVersion, revision: Int
    let placeRef, environmentId: String
    let expiresAtMs: Int64
    let nodes: [Node]

    func isCurrent(at date: Date) -> Bool {
        Double(expiresAtMs) > date.timeIntervalSince1970 * 1000
    }

    func validated(for reference: String, at date: Date = Date()) -> Bool {
        func key(_ value: String) -> Bool {
            value.range(of: #"\A[a-z][a-z0-9_]{0,47}\z"#, options: .regularExpression) != nil
        }
        guard townVersion == 1, sceneVersion == 1, placeRef == reference, TownCapability.validReference(reference),
              (0...2_147_483_647).contains(revision), isCurrent(at: date),
              expiresAtMs <= 9_007_199_254_740_991, key(environmentId),
              nodes.count <= 128, Set(nodes.map(\.id)).count == nodes.count else { return false }
        return nodes.allSatisfy {
            key($0.id) && key($0.assetId) && (0...15).contains($0.x) && (0...15).contains($0.y)
                && (0...1600).contains($0.elevationCm) && [0, 90, 180, 270].contains($0.rotation)
        }
    }
}

// One world, two projections. A renderer consumes frame() and clears the scene
// on nil. No camera movement is a visit, a chat watch, or a network action.
struct TownCamera {
    enum Projection: Equatable {
        case orthographic(x: Double, y: Double, zoom: Double)
        case perspective(target: TownScene.Node)
    }

    private let scene: TownScene
    private var overview = Projection.orthographic(x: 7.5, y: 7.5, zoom: 1)
    private var target: TownScene.Node?

    init?(scene: TownScene, placeRef: String, now: Date = Date()) {
        guard scene.validated(for: placeRef, at: now) else { return nil }
        self.scene = scene
    }

    mutating func pan(x: Double, y: Double, zoom: Double) {
        guard target == nil, x.isFinite, y.isFinite, zoom.isFinite, zoom > 0 else { return }
        overview = .orthographic(x: x, y: y, zoom: zoom)
    }

    mutating func focus(_ id: String) {
        target = scene.nodes.first { $0.id == id && $0.focusable }
    }

    mutating func back() { target = nil }

    func frame(at date: Date = Date()) -> (scene: TownScene, camera: Projection)? {
        guard scene.isCurrent(at: date) else { return nil }
        if let target { return (scene, .perspective(target: target)) }
        return (scene, overview)
    }
}
