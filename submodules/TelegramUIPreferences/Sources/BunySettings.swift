import Foundation

/// A collectible stored only in this app's local preferences and image directory.
public struct BunyLocalGift: Codable, Equatable {
    public let id: UUID
    public let name: String

    public init(id: UUID = UUID(), name: String) {
        self.id = id
        self.name = name
    }
}

/// Stores BunyGram feature flags and peer-scoped local gifts without using Telegram APIs.
public enum BunySettings {
    private static let ghostModeKey = "BunyGram.ghostModeEnabled"
    private static let nftVisualKey = "BunyGram.nftVisualEnabled"

    /// Whether to hide this account's own presence label in this app's profile UI.
    public static var ghostModeEnabled: Bool {
        get {
            UserDefaults.standard.bool(forKey: self.ghostModeKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: self.ghostModeKey)
        }
    }

    /// Whether peer profiles display locally stored collectibles.
    public static var nftVisualEnabled: Bool {
        get {
            UserDefaults.standard.bool(forKey: self.nftVisualKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: self.nftVisualKey)
        }
    }

    /// Returns gifts associated with a Telegram peer ID.
    public static func localGifts(peerId: Int64) throws -> [BunyLocalGift] {
        let key = self.localGiftsKey(peerId: peerId)
        guard let data = UserDefaults.standard.data(forKey: key) else {
            return []
        }
        return try JSONDecoder().decode([BunyLocalGift].self, from: data)
    }

    /// Adds a local gift record for a Telegram peer ID.
    public static func addLocalGift(peerId: Int64, gift: BunyLocalGift) throws {
        var gifts = try self.localGifts(peerId: peerId)
        gifts.append(gift)
        try self.storeLocalGifts(gifts, peerId: peerId)
    }

    /// Removes and returns a local gift record, if it exists.
    @discardableResult
    public static func removeLocalGift(id: UUID, peerId: Int64) throws -> BunyLocalGift? {
        var gifts = try self.localGifts(peerId: peerId)
        guard let index = gifts.firstIndex(where: { $0.id == id }) else {
            return nil
        }
        let removedGift = gifts.remove(at: index)
        try self.storeLocalGifts(gifts, peerId: peerId)
        return removedGift
    }

    /// Returns the local JPEG file URL for a gift.
    public static func localGiftImageURL(id: UUID) throws -> URL {
        return try self.localGiftImagesDirectory().appendingPathComponent("\(id.uuidString).jpg", isDirectory: false)
    }

    /// Returns the private application-support directory used for gift images.
    public static func localGiftImagesDirectory() throws -> URL {
        guard let applicationSupportDirectory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            throw CocoaError(.fileNoSuchFile)
        }
        return applicationSupportDirectory
            .appendingPathComponent("BunyGram", isDirectory: true)
            .appendingPathComponent("LocalGifts", isDirectory: true)
    }

    private static func localGiftsKey(peerId: Int64) -> String {
        return "BunyGram.localGifts.\(peerId)"
    }

    private static func storeLocalGifts(_ gifts: [BunyLocalGift], peerId: Int64) throws {
        let key = self.localGiftsKey(peerId: peerId)
        if gifts.isEmpty {
            UserDefaults.standard.removeObject(forKey: key)
        } else {
            UserDefaults.standard.set(try JSONEncoder().encode(gifts), forKey: key)
        }
    }
}
