import Foundation
import Jettison

/// Canned facts for tests and previews — no disk, no tools.
public struct FakeInventorySource: InventorySource {
    public struct FakeFailure: Error, LocalizedError {
        public let category: CleanupCategory
        public var errorDescription: String? { "Fake failure scanning \(category.title)" }
    }

    public var entriesByCategory: [CleanupCategory: [DiscoveredEntry]]
    public var failingCategories: Set<CleanupCategory>

    public init(entries: [CleanupCategory: [DiscoveredEntry]] = [:],
                failingCategories: Set<CleanupCategory> = []) {
        self.entriesByCategory = entries
        self.failingCategories = failingCategories
    }

    public func entries(for category: CleanupCategory, settings: Settings,
                        progress: @escaping @Sendable (String) -> Void) async throws -> [DiscoveredEntry] {
        if failingCategories.contains(category) { throw FakeFailure(category: category) }
        return entriesByCategory[category] ?? []
    }
}
