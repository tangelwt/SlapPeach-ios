import CryptoKit
import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

struct MobileConfiguration: Codable {
    struct Copy: Codable {
        let en: String
        let zh: String

        var isValid: Bool {
            [en, zh].allSatisfy {
                !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    && $0.utf16.count <= 120
                    && $0.rangeOfCharacter(from: .controlCharacters) == nil
            }
        }

        var localized: String {
            Bundle.main.preferredLocalizations.first?.hasPrefix("zh") == true ? zh : en
        }
    }

    let schemaVersion: Int
    let peopleLoadingDelayMs: Int
    let showPeachDrop: Bool
    let showPeachIsland: Bool
    let loadingCopy: Copy?
    let pulseAnnouncement: Copy?
    let islandArt: String?

    static let bundled = MobileConfiguration(
        schemaVersion: 1, peopleLoadingDelayMs: 3500, showPeachDrop: true, showPeachIsland: true,
        loadingCopy: nil, pulseAnnouncement: nil, islandArt: nil
    )

    var isValid: Bool {
        schemaVersion == 1 && (0...8000).contains(peopleLoadingDelayMs)
            && (loadingCopy?.isValid ?? true) && (pulseAnnouncement?.isValid ?? true)
            && (islandArt.map(Self.validDigest) ?? true)
    }

    static func validDigest(_ digest: String) -> Bool {
        digest.range(of: #"\A[a-f0-9]{64}\z"#, options: .regularExpression) != nil
    }
}

private struct IslandArtwork: Codable {
    private struct Manifest: Decodable {
        let schemaVersion: Int
        let textures: [String: String]
    }

    static let maxSize = 800 * 1024
    let digest: String
    let payload: Data

    var isValid: Bool {
        guard MobileConfiguration.validDigest(digest), payload.count <= Self.maxSize,
              MobileRelease.hash(payload) == digest,
              let pack = try? JSONDecoder().decode(Manifest.self, from: payload), pack.schemaVersion == 1,
              !pack.textures.isEmpty else { return false }
        return pack.textures.allSatisfy { slot, value in
            guard ["plazaMural", "civicPoster", "civicScreen"].contains(slot), value.utf8.count <= 262_144,
                  let bytes = Data(base64Encoded: value), bytes.count <= 192 * 1024,
                  let source = CGImageSourceCreateWithData(bytes as CFData, nil),
                  let kind = CGImageSourceGetType(source), kind as String == UTType.png.identifier,
                  CGImageSourceGetCount(source) == 1, CGImageSourceGetStatus(source) == .statusComplete,
                  let image = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any],
                  let width = image[kCGImagePropertyPixelWidth as String] as? Int,
                  let height = image[kCGImagePropertyPixelHeight as String] as? Int else { return false }
            return (1...1024).contains(width) && (1...1024).contains(height)
        }
    }
}

@MainActor
final class MobileRelease: ObservableObject {
    static let shared = MobileRelease()
    @Published private(set) var config: MobileConfiguration

    private let folder: URL
    private let network: URLSession
    private var artwork: IslandArtwork?
    private var updating = false

    private init() {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let origin = Self.hash(Data(APIConfig.baseURL.absoluteString.utf8))
        folder = caches.appendingPathComponent("MobileRelease", isDirectory: true)
            .appendingPathComponent(origin, isDirectory: true)
        let settings = URLSessionConfiguration.ephemeral
        settings.timeoutIntervalForRequest = 6
        settings.timeoutIntervalForResource = 12
        settings.httpShouldSetCookies = false
        settings.httpCookieStorage = nil
        settings.urlCache = nil
        network = URLSession(configuration: settings)

        config = .bundled
        if let data = try? Data(contentsOf: folder.appendingPathComponent("mobile-config.json")),
           data.count <= 16 * 1024, let saved = try? JSONDecoder().decode(MobileConfiguration.self, from: data),
           saved.isValid {
            config = saved
        }
        if config.islandArt != nil,
           let data = try? Data(contentsOf: folder.appendingPathComponent("island-art.json")),
           data.count <= 1_100 * 1024, let saved = try? JSONDecoder().decode(IslandArtwork.self, from: data),
           saved.isValid {
            artwork = saved
        }
    }

    var cachedIslandArt: String? { artwork?.payload.base64EncodedString() }

    func refresh() async {
        guard !updating else { return }
        updating = true
        defer { updating = false }

        do {
            let data = try await download("/mobile/config", maxSize: 16 * 1024)
            let next = try JSONDecoder().decode(MobileConfiguration.self, from: data)
            guard next.isValid, !Task.isCancelled else { return }
            config = next
            try? persist(data, as: "mobile-config.json")

            guard let digest = next.islandArt else {
                artwork = nil
                try? FileManager.default.removeItem(at: folder.appendingPathComponent("island-art.json"))
                return
            }
            guard artwork?.digest != digest else { return }
            let payload = try await download("/mobile/island-art/\(digest).json", maxSize: IslandArtwork.maxSize)
            let candidate = IslandArtwork(digest: digest, payload: payload)
            guard candidate.isValid, !Task.isCancelled else { return }
            try persist(JSONEncoder().encode(candidate), as: "island-art.json")
            artwork = candidate
        } catch {
            // The last good configuration and art are usable while offline.
        }
    }

    private func persist(_ data: Data, as name: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: folder.appendingPathComponent(name), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    private func download(_ route: String, maxSize: Int) async throws -> Data {
        guard let url = URL(string: route, relativeTo: APIConfig.baseURL)?.absoluteURL else {
            throw APIClientError.invalidResponse
        }
        let (file, response) = try await network.download(from: url)
        defer { try? FileManager.default.removeItem(at: file) }
        guard let http = response as? HTTPURLResponse, http.statusCode == 200, http.url == url,
              http.mimeType == "application/json",
              let size = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              size > 0, size <= maxSize else { throw APIClientError.invalidResponse }
        return try Data(contentsOf: file)
    }

    nonisolated static func hash(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
