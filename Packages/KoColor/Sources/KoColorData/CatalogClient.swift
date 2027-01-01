import CryptoKit
import Foundation
import KoColorModel

/// Problems loading the catalog, with messages for people.
public enum CatalogError: LocalizedError, Equatable {
    case offline
    case unavailable
    case untrusted
    case damaged

    public var errorDescription: String? {
        switch self {
        case .offline: String(localized: "You're offline. Connect to the internet to browse the KoColor catalog.")
        case .unavailable: String(localized: "The KoColor catalog isn't available right now. Try again later.")
        case .untrusted: String(localized: "The catalog couldn't be verified, so KoColor didn't use it.")
        case .damaged: String(localized: "A catalog download was damaged. Try again.")
        }
    }
}

/// Gets the catalog. The real one downloads it; tests and previews use samples.
public protocol CatalogSource: Sendable {
    func manifest() async throws -> CatalogManifest
    /// A pack's products. `keyID` is the verified manifest's signing key.
    func contents(of pack: CatalogPack, keyID: String) async throws -> CatalogPackContents
}

/// Where the catalog comes from, and the keys it must be signed with.
public enum CatalogTrust {
    /// Tried in order. Both serve the same signed files.
    public static let baseURLs = [
        URL(string: "https://cdn.kocolor.com/inventory/dist/")!,
        URL(string: "https://kocolor-cdn.pages.dev/inventory/dist/")!,
    ]

    /// Images and files are only loaded from these hosts.
    public static let hosts: Set<String> = ["cdn.kocolor.com", "kocolor-cdn.pages.dev"]

    /// KoColor's Ed25519 root key, pinned in the app (the same key the Android app pins).
    static let kocolorRootKey = "cb2958775e659815c07275134366f9702dc7a8c542c61faf41b9b340f9957ce5"
    static let zoeNudeRootKey = "d8fcee05ce89663e80e53f77cfb4761e12d64743a1313499fc0206cae772b409"

    /// Key IDs the catalog names, and the pinned key each one must verify against.
    static let keys: [String: String] = [
        "atelier-dev-01": kocolorRootKey,
        "atelier-prod-01": kocolorRootKey,
        "fashion-prod-01": kocolorRootKey,
        "cosmetics-prod-01": kocolorRootKey,
        "zoenude-prod-01": zoeNudeRootKey,
    ]

    /// Only catalog URLs on KoColor's own HTTPS hosts are used.
    public static func isTrusted(_ url: URL?) -> Bool {
        guard let url, url.scheme == "https", let host = url.host() else { return false }
        return hosts.contains(host)
    }

    static func publicKey(for keyID: String) -> Curve25519.Signing.PublicKey? {
        keys[keyID].flatMap { Data(hex: $0) }.flatMap { try? Curve25519.Signing.PublicKey(rawRepresentation: $0) }
    }
}

/// Downloads the catalog from KoColor's servers and checks everything before using it.
///
/// - The manifest's `data` is verified, byte for byte, against its Ed25519 signature.
/// - Each pack file must match the manifest's size, SHA-256 and Ed25519 signature before it's
///   decompressed, and must decompress to exactly the size the manifest says.
/// - Verified files are kept in the Caches folder, so the catalog still opens offline.
///
/// Nothing about the person is sent: these are plain downloads of public files.
public struct CatalogClient: CatalogSource {
    private let session: URLSession
    private let cacheDirectory: URL?
    /// The largest pack file accepted, before and after decompression.
    static let maxPackBytes = 32 << 20

    public init(session: URLSession = .shared, cacheDirectory: URL? = CatalogClient.defaultCacheDirectory) {
        self.session = session
        self.cacheDirectory = cacheDirectory
    }

    public static var defaultCacheDirectory: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appending(path: "KoColorCatalog", directoryHint: .isDirectory)
    }

    public func manifest() async throws -> CatalogManifest {
        var lastError: Error = CatalogError.unavailable
        for base in CatalogTrust.baseURLs {
            do {
                let raw = try await download(base.appending(path: "manifest.json"))
                let manifest = try Self.verifiedManifest(raw)
                try? save(raw, as: "manifest.json")
                return manifest
            } catch {
                lastError = error
            }
        }
        // Offline, or both servers failed: use the last verified manifest, checked again.
        if let cached = load("manifest.json"), let manifest = try? Self.verifiedManifest(cached) {
            return manifest
        }
        throw lastError
    }

    public func contents(of pack: CatalogPack, keyID: String) async throws -> CatalogPackContents {
        // `pack` comes from a manifest whose signature was checked; its hash and signature
        // now vouch for the pack file.
        let trusted = pack
        guard let key = CatalogTrust.publicKey(for: keyID) else { throw CatalogError.untrusted }
        let cacheName = "\(trusted.sha256).kpkg"
        if let cached = load(cacheName), let contents = try? Self.verifiedContents(cached, pack: trusted, key: key) {
            return contents
        }
        var lastError: Error = CatalogError.unavailable
        for base in CatalogTrust.baseURLs {
            do {
                let file = try await download(base.appending(path: trusted.endpoint), limit: trusted.compressedSize)
                let contents = try Self.verifiedContents(file, pack: trusted, key: key)
                try? save(file, as: cacheName)
                return contents
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    // MARK: Verification

    /// Checks the manifest's signature over the exact bytes of its `data` object, then decodes it.
    static func verifiedManifest(_ raw: Data) throws -> CatalogManifest {
        struct Envelope: Decodable {
            var signature: String
            var data: CatalogManifest
        }
        guard let envelope = try? JSONDecoder().decode(Envelope.self, from: raw),
              let signedBytes = rawValue(of: "data", in: raw),
              let signature = Data(hex: envelope.signature),
              let key = CatalogTrust.publicKey(for: envelope.data.keyID),
              key.isValidSignature(signature, for: signedBytes) else {
            throw CatalogError.untrusted
        }
        return envelope.data
    }

    /// Checks a pack file against the manifest, then decompresses and decodes it.
    static func verifiedContents(_ file: Data, pack: CatalogPack, key: Curve25519.Signing.PublicKey) throws -> CatalogPackContents {
        guard file.count == pack.compressedSize, file.count <= maxPackBytes else { throw CatalogError.damaged }
        let digest = SHA256.hash(data: file).map { String(format: "%02x", $0) }.joined()
        guard digest == pack.sha256.lowercased(),
              let signature = Data(hex: pack.signature),
              key.isValidSignature(signature, for: file) else { throw CatalogError.untrusted }
        guard pack.compression == "zstd", Zstd.isZstd(file),
              let json = try? Zstd.decompress(file, limit: maxPackBytes),
              json.count == pack.uncompressedSize,
              let contents = try? JSONDecoder().decode(CatalogPackContents.self, from: json) else {
            throw CatalogError.damaged
        }
        return contents
    }

    /// The raw bytes of a top-level JSON object value, found by matching braces outside strings.
    /// The signature covers these exact bytes, so they mustn't be re-encoded.
    static func rawValue(of key: String, in json: Data) -> Data? {
        let bytes = [UInt8](json)
        let needle = [UInt8]("\"\(key)\":".utf8)
        guard let keyStart = bytes.firstRange(of: needle)?.upperBound,
              let start = bytes[keyStart...].firstIndex(where: { $0 == UInt8(ascii: "{") }) else { return nil }
        var depth = 0
        var inString = false
        var escaped = false
        for index in start..<bytes.count {
            let byte = bytes[index]
            if escaped { escaped = false; continue }
            switch byte {
            case UInt8(ascii: "\\"): escaped = inString
            case UInt8(ascii: "\""): inString.toggle()
            case UInt8(ascii: "{"), UInt8(ascii: "["): if !inString { depth += 1 }
            case UInt8(ascii: "}"), UInt8(ascii: "]"):
                if !inString {
                    depth -= 1
                    if depth == 0 { return Data(bytes[start...index]) }
                }
            default: break
            }
        }
        return nil
    }

    // MARK: Network and cache

    private func download(_ url: URL, limit: Int = 1 << 20) async throws -> Data {
        guard CatalogTrust.isTrusted(url) else { throw CatalogError.untrusted }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue("application/json, application/octet-stream", forHTTPHeaderField: "Accept")
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError where [.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed].contains(error.code) {
            throw CatalogError.offline
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw CatalogError.unavailable
        }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw CatalogError.unavailable }
        guard data.count <= max(limit, 1 << 20) else { throw CatalogError.damaged }
        return data
    }

    private func save(_ data: Data, as name: String) throws {
        guard let cacheDirectory else { return }
        try FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        try data.write(to: cacheDirectory.appending(path: name), options: .atomic)
    }

    private func load(_ name: String) -> Data? {
        cacheDirectory.flatMap { try? Data(contentsOf: $0.appending(path: name)) }
    }

    /// Deletes downloaded catalog files.
    public func clearCache() {
        if let cacheDirectory { try? FileManager.default.removeItem(at: cacheDirectory) }
    }
}

extension Data {
    /// Bytes from a hex string, or `nil` if it isn't hex.
    init?(hex: String) {
        guard hex.count % 2 == 0 else { return nil }
        var data = Data(capacity: hex.count / 2)
        var index = hex.startIndex
        while index < hex.endIndex {
            let next = hex.index(index, offsetBy: 2)
            guard let byte = UInt8(hex[index..<next], radix: 16) else { return nil }
            data.append(byte)
            index = next
        }
        self = data
    }
}
