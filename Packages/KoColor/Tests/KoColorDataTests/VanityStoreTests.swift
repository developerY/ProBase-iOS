import Foundation
import Testing
@testable import KoColorData
import KoColorModel

@MainActor
@Suite struct VanityStoreTests {
    @Test func roundTripKeepsColorDatesAndPrice() throws {
        let store = VanityStore(inMemory: true)
        let opened = Date(timeIntervalSince1970: 1_780_000_000)
        let item = VanityItem(name: "Lipstick", brand: "Rouge", group: .lips, color: RGBColor(hex: "#A50F2D"),
                              opened: opened, paoMonths: 12, price: Decimal(string: "24.99")!)
        store.save(item)
        let saved = try #require(store.item(id: item.id))
        #expect(saved.color?.hex == "#A50F2D")
        #expect(saved.opened == opened)
        #expect(saved.paoMonths == 12)
        #expect(saved.price == Decimal(string: "24.99")!)
        #expect(!saved.hasPhoto)
    }

    @Test func firstUseOpensBeautyButNotClothes() throws {
        let store = VanityStore(inMemory: true)
        let blush = VanityItem(name: "Blush", group: .cheeks)
        let shirt = VanityItem(name: "Shirt", group: .tops)
        store.save(blush)
        store.save(shirt)
        store.use(blush)
        store.use(blush)
        store.use(shirt)
        #expect(store.item(id: blush.id)?.uses == 2)
        #expect(store.item(id: blush.id)?.opened != nil)
        #expect(store.item(id: shirt.id)?.opened == nil)
    }

    @Test func photosAreStoredSeparately() throws {
        let store = VanityStore(inMemory: true)
        let item = VanityItem(name: "Dress", group: .dresses)
        store.save(item)
        store.setPhoto(Data([9, 9]), for: item.id)
        #expect(store.item(id: item.id)?.hasPhoto == true)
        #expect(store.photo(for: item.id) == Data([9, 9]))

        // Saving edits keeps the photo.
        var edited = try #require(store.item(id: item.id))
        edited.name = "Linen Dress"
        store.save(edited)
        #expect(store.photo(for: item.id) == Data([9, 9]))

        store.setPhoto(nil, for: item.id)
        #expect(store.item(id: item.id)?.hasPhoto == false)
        #expect(store.photo(for: item.id) == nil)
    }

    @Test func deleteAndDeleteAll() {
        let store = VanityStore(inMemory: true)
        let a = VanityItem(name: "A", group: .face)
        store.save(a)
        store.save(VanityItem(name: "B", group: .shoes))
        store.delete(a)
        #expect(store.items.map(\.name) == ["B"])
        store.deleteAll()
        #expect(store.items.isEmpty)
        #expect(store.lastError == nil)
    }
}
