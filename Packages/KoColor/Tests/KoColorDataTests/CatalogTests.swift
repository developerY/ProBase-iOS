import CryptoKit
import Foundation
import Testing
@testable import KoColorData
@testable import KoColorModel

private func fixture(_ name: String) throws -> Data {
    let url = try #require(Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures"))
    return try Data(contentsOf: url)
}

@Suite("Zstandard")
struct ZstdTests {
    @Test func decodesARealCatalogPack() throws {
        let manifest = try CatalogClient.verifiedManifest(try fixture("manifest.json"))
        let pack = try #require(manifest.packs.first { $0.id == "kocolor-grooming-vault" })
        let json = try Zstd.decompress(try fixture("kocolor-grooming-vault.kpkg"))
        #expect(json.count == pack.uncompressedSize)
        let contents = try JSONDecoder().decode(CatalogPackContents.self, from: json)
        #expect(contents.products.count == pack.itemCount)
    }

    @Test func decodesRawAndRLEBlocks() throws {
        // Single-segment frame with a 1-byte content size (7): a raw block "abcd", then an RLE block "zzz".
        var frame: [UInt8] = [0x28, 0xB5, 0x2F, 0xFD, 0x20, 7]
        frame += [UInt8(4 << 3), 0, 0] + Array("abcd".utf8)          // raw, not last
        frame += [UInt8((3 << 3) | (1 << 1) | 1), 0, 0, UInt8(ascii: "z")]   // RLE, last
        #expect(String(decoding: try Zstd.decompress(Data(frame)), as: UTF8.self) == "abcdzzz")
    }

    @Test func skipsSkippableFramesAndChecksContentSize() throws {
        let skippable: [UInt8] = [0x50, 0x2A, 0x4D, 0x18, 2, 0, 0, 0, 0xAA, 0xBB]
        let frame: [UInt8] = [0x28, 0xB5, 0x2F, 0xFD, 0x20, 2, UInt8((2 << 3) | 1), 0, 0, 0x68, 0x69]
        #expect(try Zstd.decompress(Data(skippable + frame)) == Data("hi".utf8))
        var wrongSize = frame
        wrongSize[5] = 3
        #expect(throws: Zstd.DecodeError.self) { try Zstd.decompress(Data(wrongSize)) }
    }

    @Test func checksContentChecksums() throws {
        // Checksum flag set; the trailing 4 bytes are the low half of XXH64("hi").
        let checksum = UInt32(truncatingIfNeeded: XXH64.hash(Array("hi".utf8)))
        var frame: [UInt8] = [0x28, 0xB5, 0x2F, 0xFD, 0x24, 2, UInt8((2 << 3) | 1), 0, 0, 0x68, 0x69]
        frame += withUnsafeBytes(of: checksum.littleEndian, Array.init)
        #expect(try Zstd.decompress(Data(frame)) == Data("hi".utf8))
        frame[frame.count - 1] ^= 0xFF
        #expect(throws: Zstd.DecodeError.checksumMismatch) { try Zstd.decompress(Data(frame)) }
    }

    @Test func rejectsOtherDataAndBombs() throws {
        #expect(throws: Zstd.DecodeError.notZstd) { try Zstd.decompress(Data("{}".utf8)) }
        #expect(throws: Zstd.DecodeError.tooLarge) { try Zstd.decompress(try fixture("kocolor-grooming-vault.kpkg"), limit: 1000) }
    }

    @Test func xxh64MatchesReferenceValues() {
        #expect(XXH64.hash([UInt8]()) == 0xEF46_DB37_51D8_E999)
        #expect(XXH64.hash(Array("abc".utf8)) == 0x44BC_2CF5_AD77_0999)
    }
}

@Suite("Catalog verification")
struct CatalogVerificationTests {
    @Test func acceptsTheSignedManifest() throws {
        let manifest = try CatalogClient.verifiedManifest(try fixture("manifest.json"))
        #expect(manifest.packs.count == 20)
        #expect(manifest.packs.contains { $0.isComplete })
    }

    @Test func rejectsATamperedManifest() throws {
        var raw = String(decoding: try fixture("manifest.json"), as: UTF8.self)
        raw = raw.replacingOccurrences(of: "Grooming Rituals", with: "Grooming Ritualz")
        #expect(throws: CatalogError.untrusted) { try CatalogClient.verifiedManifest(Data(raw.utf8)) }
    }

    @Test func rejectsAnUnknownKey() throws {
        var raw = String(decoding: try fixture("manifest.json"), as: UTF8.self)
        raw = raw.replacingOccurrences(of: "\"atelier-dev-01\"", with: "\"someone-else\"")
        #expect(throws: CatalogError.untrusted) { try CatalogClient.verifiedManifest(Data(raw.utf8)) }
    }

    @Test func checksPackFiles() throws {
        let manifest = try CatalogClient.verifiedManifest(try fixture("manifest.json"))
        let pack = try #require(manifest.packs.first { $0.id == "kocolor-grooming-vault" })
        let key = try #require(CatalogTrust.publicKey(for: manifest.keyID))
        let file = try fixture("kocolor-grooming-vault.kpkg")
        #expect(try CatalogClient.verifiedContents(file, pack: pack, key: key).products.count == 7)

        var tampered = file
        tampered[tampered.count / 2] ^= 0x01
        #expect(throws: CatalogError.untrusted) { try CatalogClient.verifiedContents(tampered, pack: pack, key: key) }
        #expect(throws: CatalogError.damaged) { try CatalogClient.verifiedContents(file + [0], pack: pack, key: key) }
    }

    @Test func findsTheExactSignedBytes() {
        let json = Data(#"{"signature":"x","data":{"a":"}{\"","b":[1,{"c":2}]},"z":1}"#.utf8)
        #expect(CatalogClient.rawValue(of: "data", in: json) == Data(#"{"a":"}{\"","b":[1,{"c":2}]}"#.utf8))
    }

    @Test func onlyTrustsKoColorHosts() {
        #expect(CatalogTrust.isTrusted(URL(string: "https://cdn.kocolor.com/inventory/dist/a.webp")))
        #expect(!CatalogTrust.isTrusted(URL(string: "http://cdn.kocolor.com/a.webp")))
        #expect(!CatalogTrust.isTrusted(URL(string: "https://example.com/a.webp")))
    }
}

@Suite("Catalog products")
@MainActor
struct CatalogProductTests {
    @Test func mapsCategoriesToGroups() {
        func group(_ macro: String, _ micro: String) -> ItemGroup {
            CatalogProduct(id: "x", name: "x", macroCategory: macro, microCategory: micro).group
        }
        #expect(group("LIPS", "LIPSTICK") == .lips)
        #expect(group("PREP", "LIP_CARE") == .lips)
        #expect(group("PREP", "SERUM") == .skincare)
        #expect(group("HYGIENE", "SOAP") == .body)
        #expect(group("APPAREL", "PANTS") == .bottoms)
        #expect(group("APPAREL", "ONE_PIECE") == .dresses)
        #expect(group("SOMETHING_NEW", "X") == .accessories)
    }

    @Test func becomesAVanityItem() throws {
        let product = SampleCatalogSource.products[0]
        let item = product.vanityItem()
        #expect(item.catalogID == "sample-1")
        #expect(item.group == .lips)
        #expect(item.color?.hex == "#A50F2D")
        #expect(item.paoMonths == 12)
        #expect(item.price == 24)
        #expect(item.notes.contains("Cherry Velvet"))
    }

    @Test func keepsTheCatalogIDWhenSaved() {
        let store = VanityStore(inMemory: true)
        store.save(SampleCatalogSource.products[1].vanityItem())
        #expect(store.items.first?.catalogID == "sample-2")
    }

    @Test func storeLoadsPacksAndSearches() async {
        let catalog = CatalogStore(source: SampleCatalogSource())
        await catalog.loadManifest()
        let pack = try! #require(catalog.packs.first)
        await catalog.load(pack)
        #expect(catalog.products[pack.id]?.count == 3)
        #expect(catalog.search("trench").map(\.id) == ["sample-3"])
        #expect(catalog.search("peach gloss").count == 1)
    }
}
