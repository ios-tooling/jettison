import Foundation

/// Where facts come from. The real source shells out to simctl and walks the
/// filesystem; tests supply canned entries.
public protocol InventorySource: Sendable {
    func entries(for category: CleanupCategory, settings: Settings,
                 progress: @escaping @Sendable (String) -> Void) async throws -> [DiscoveredEntry]
}
