import Foundation

/// Compiles selected items into phase-ordered steps. Runtime deletions pull in
/// their chasers — an unavailable-device sweep and an orphaned-dyld-cache
/// sweep — as ordinary steps, deduplicated.
enum PlanBuilder {
    static let dyldCacheRoot = "/Library/Developer/CoreSimulator/Caches/dyld"

    static func plan(for items: [Item]) -> CleanPlan {
        var methods: [(method: DeletionMethod, itemIDs: [Item.ID], bytes: Int64)] =
            items.map { ($0.method, [$0.id], $0.sizeBytes) }

        let deletesRuntimes = items.contains {
            if case .simctlRuntimeDelete = $0.method { return true }
            return false
        }
        if deletesRuntimes {
            if !items.contains(where: { $0.method == .simctlDeleteUnavailable }) {
                methods.append((.simctlDeleteUnavailable, [], 0))
            }
            methods.append((.dyldCacheSweep(path: dyldCacheRoot), [], 0))
        }

        let ordered = methods.sorted { $0.method.phase < $1.method.phase }
        let steps = ordered.enumerated().map { index, entry in
            CleanPlan.Step(id: index, phase: entry.method.phase, method: entry.method,
                           itemIDs: entry.itemIDs, estimatedBytes: entry.bytes)
        }
        return CleanPlan(steps: steps)
    }
}
