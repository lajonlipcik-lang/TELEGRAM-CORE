import XCTest
import TelegramUIPreferences

final class BunySettingsTests: XCTestCase {
    func testSettingsPersistAndLocalGiftsAreScopedToPeer() throws {
        let previousGhostMode = BunySettings.ghostModeEnabled
        let previousNFTVisual = BunySettings.nftVisualEnabled
        defer {
            BunySettings.ghostModeEnabled = previousGhostMode
            BunySettings.nftVisualEnabled = previousNFTVisual
        }

        BunySettings.ghostModeEnabled = !previousGhostMode
        BunySettings.nftVisualEnabled = !previousNFTVisual
        XCTAssertEqual(BunySettings.ghostModeEnabled, !previousGhostMode)
        XCTAssertEqual(BunySettings.nftVisualEnabled, !previousNFTVisual)

        let peerId = Int64.random(in: 1 ..< Int64.max)
        let otherPeerId = peerId + 1
        let gift = BunyLocalGift(name: "Local test gift")
        defer {
            do {
                _ = try BunySettings.removeLocalGift(id: gift.id, peerId: peerId)
            } catch {
                XCTFail("Could not clean up local test gift: \(error)")
            }
        }

        try BunySettings.addLocalGift(peerId: peerId, gift: gift)
        XCTAssertEqual(try BunySettings.localGifts(peerId: peerId), [gift])
        XCTAssertEqual(try BunySettings.localGifts(peerId: otherPeerId), [])
        XCTAssertEqual(try BunySettings.removeLocalGift(id: gift.id, peerId: peerId), Optional(gift))
        XCTAssertEqual(try BunySettings.localGifts(peerId: peerId), [])
    }
}
