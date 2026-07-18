import Foundation

/// One cleanable thing: a runtime image, a DerivedData folder, a download, …
public struct Item: Identifiable, Hashable, Sendable {
    /// Stable across rescans — derived from the category plus the item's native key
    /// (UDID, runtime identifier, or path), so approvals survive a refresh.
    public struct ID: RawRepresentable, Hashable, Sendable, Codable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public init(category: CleanupCategory, key: String) {
            self.rawValue = "\(category.rawValue):\(key)"
        }
    }

    public enum Tier: Hashable, Sendable {
        /// A crisp rule matched; safe to clean without human review.
        case auto(reason: String)
        /// Ambiguous; a human approves it in the review list. Chips explain why it's here.
        case review(chips: [SuggestionChip])
    }

    public let id: ID
    public let category: CleanupCategory
    public let title: String
    public let detail: String?
    public let url: URL?
    public let sizeBytes: Int64
    public let lastUsedAt: Date?
    public let tier: Tier
    public let method: DeletionMethod

    public init(id: ID, category: CleanupCategory, title: String, detail: String? = nil,
                url: URL? = nil, sizeBytes: Int64, lastUsedAt: Date? = nil,
                tier: Tier, method: DeletionMethod) {
        self.id = id
        self.category = category
        self.title = title
        self.detail = detail
        self.url = url
        self.sizeBytes = sizeBytes
        self.lastUsedAt = lastUsedAt
        self.tier = tier
        self.method = method
    }

    public var isAuto: Bool {
        if case .auto = tier { return true }
        return false
    }

    public var chips: [SuggestionChip] {
        if case .review(let chips) = tier { return chips }
        return []
    }
}
