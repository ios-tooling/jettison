import Foundation

/// The durable record of one clean. Failures are data, never thrown.
public struct CleanReport: Codable, Sendable, Equatable {
    public struct Failure: Codable, Sendable, Hashable {
        public let itemID: Item.ID
        public let message: String

        public init(itemID: Item.ID, message: String) {
            self.itemID = itemID
            self.message = message
        }
    }

    public let startedAt: Date
    public let finishedAt: Date
    public let freedBytes: Int64
    public let cleanedItemIDs: [Item.ID]
    public let failures: [Failure]

    public init(startedAt: Date, finishedAt: Date, freedBytes: Int64,
                cleanedItemIDs: [Item.ID], failures: [Failure]) {
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.freedBytes = freedBytes
        self.cleanedItemIDs = cleanedItemIDs
        self.failures = failures
    }
}
