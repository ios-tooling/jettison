import Foundation
import Observation

/// One category's slice of the scan — its own little phase machine, so a slow
/// Archives walk doesn't block the DerivedData section from rendering.
@MainActor @Observable
public final class CategoryState: Identifiable {
    public enum Phase: Equatable, Sendable {
        case idle, scanning, ready, cleaning
        case failed(String)
    }

    public let category: CleanupCategory
    public nonisolated var id: CleanupCategory { category }

    public private(set) var phase: Phase = .idle
    public private(set) var items: [Item] = []
    public private(set) var lastScannedAt: Date?

    public var autoItems: [Item] { items.filter(\.isAuto) }
    public var reviewItems: [Item] { items.filter { !$0.isAuto } }
    public var totalBytes: Int64 { items.reduce(0) { $0 + $1.sizeBytes } }

    init(category: CleanupCategory) {
        self.category = category
    }

    func begin() { phase = .scanning }

    func finish(items: [Item], at date: Date) {
        self.items = items
        lastScannedAt = date
        phase = .ready
    }

    func fail(_ message: String) { phase = .failed(message) }

    func beginCleaning() { phase = .cleaning }

    func settle() { phase = .ready }

    func removeItems(withIDs ids: Set<Item.ID>) {
        items.removeAll { ids.contains($0.id) }
    }
}
