import Foundation
import Observation

/// The root model: SwiftUI binds to it directly. Scanning fills the
/// per-category states; `clean()` executes the compiled plan; the nudge keeps
/// `reclaimableBytes` fresh in the background.
@MainActor @Observable
public final class Jettison {
    public enum Phase: Equatable, Sendable {
        case idle, scanning, ready, cleaning
    }

    public internal(set) var phase: Phase = .idle
    public internal(set) var progress = ScanProgress()
    public let categories: [CategoryState]
    public var approved: Set<Item.ID> = []
    /// Items the host has opted out of cleaning — auto items included. The
    /// framework never prunes this set (IDs are stable across rescans), so a
    /// host can persist it and re-apply it on launch.
    public var excluded: Set<Item.ID> = []
    public var settings: Settings

    /// What a clean would free right now: auto items plus approved review
    /// items, minus anything excluded.
    public internal(set) var reclaimableBytes: Int64 = 0
    public internal(set) var lastEstimateAt: Date?
    public internal(set) var lastReport: CleanReport?
    public internal(set) var history: [CleanReport] = []

    /// When set, every `CleanReport` is appended here as JSON and pruned to 12 months.
    public var historyDirectory: URL? {
        didSet { loadHistory() }
    }

    /// Fired once when the background estimate crosses `settings.nudgeThresholdBytes`;
    /// re-arms after a clean or when the estimate drops back below.
    public var onNudge: ((Int64) -> Void)?

    let inventory: any InventorySource
    let executor: any DeletionExecuting
    let now: @Sendable () -> Date
    var scanTask: Task<Void, Never>?
    var nudgeTask: Task<Void, Never>?
    var nudgeArmed = true

    public convenience init(settings: Settings = Settings()) {
        self.init(settings: settings, inventory: DiskInventory(), executor: SystemExecutor())
    }

    public init(settings: Settings = Settings(), inventory: any InventorySource,
                executor: any DeletionExecuting, now: @escaping @Sendable () -> Date = { Date() }) {
        self.settings = settings
        self.inventory = inventory
        self.executor = executor
        self.now = now
        self.categories = CleanupCategory.allCases.map { CategoryState(category: $0) }
    }

    public subscript(category: CleanupCategory) -> CategoryState {
        categories.first { $0.category == category }!
    }

    public func approve(_ id: Item.ID) {
        approved.insert(id)
        updateReclaimableFromItems()
    }

    public func revoke(_ id: Item.ID) {
        approved.remove(id)
        updateReclaimableFromItems()
    }

    public func approveAll(in category: CleanupCategory) {
        for item in self[category].reviewItems { approved.insert(item.id) }
        updateReclaimableFromItems()
    }

    public func exclude(_ id: Item.ID) {
        excluded.insert(id)
        updateReclaimableFromItems()
    }

    public func include(_ id: Item.ID) {
        excluded.remove(id)
        updateReclaimableFromItems()
    }

    public func plan() -> CleanPlan { PlanBuilder.plan(for: selectedItems) }

    var selectedItems: [Item] {
        categories.flatMap(\.items).filter {
            ($0.isAuto || approved.contains($0.id)) && !excluded.contains($0.id)
        }
    }

    func updateReclaimableFromItems() {
        reclaimableBytes = selectedItems.reduce(0) { $0 + $1.sizeBytes }
    }
}
