import Foundation

extension Jettison {
    /// Executes the current plan: auto items plus approved review items,
    /// phase-ordered, validated where the owning tool supports a dry run.
    /// Per-step failures land in the report; nothing throws wholesale.
    @discardableResult
    public func clean() async -> CleanReport? {
        guard phase == .ready else { return nil }
        let plan = plan()
        guard !plan.isEmpty else { return nil }

        phase = .cleaning
        for category in CleanupCategory.allCases where !self[category].items.isEmpty {
            self[category].beginCleaning()
        }
        progress = ScanProgress()
        progress.totalCategories = plan.steps.count

        let started = now()
        let executor = self.executor
        var freed: Int64 = 0
        var cleanedIDs: [Item.ID] = []
        var failures: [CleanReport.Failure] = []
        var anyRuntimeDeleted = false

        for step in plan.steps {
            progress.detail = step.commandPreview
            defer { progress.completedCategories += 1 }

            if step.itemIDs.isEmpty, step.phase >= .unavailableSweep, !anyRuntimeDeleted,
               step.phase != .fileOperations {
                continue    // chaser with nothing to chase
            }

            do {
                if case .simctlRuntimeDelete = step.method {
                    _ = try await executor.execute(step, dryRun: true)
                }
                freed += try await executor.execute(step, dryRun: false)
                cleanedIDs.append(contentsOf: step.itemIDs)
                if case .simctlRuntimeDelete = step.method { anyRuntimeDeleted = true }
            } catch {
                let message = error.localizedDescription
                if step.itemIDs.isEmpty {
                    failures.append(.init(itemID: Item.ID(rawValue: "chaser:\(step.commandPreview)"),
                                          message: message))
                } else {
                    failures.append(contentsOf: step.itemIDs.map { .init(itemID: $0, message: message) })
                }
            }
        }

        let report = CleanReport(startedAt: started, finishedAt: now(), freedBytes: freed,
                                 cleanedItemIDs: cleanedIDs, failures: failures)
        lastReport = report
        appendHistory(report)

        let cleanedSet = Set(cleanedIDs)
        for category in categories {
            category.removeItems(withIDs: cleanedSet)
            category.settle()
        }
        approved.subtract(cleanedSet)
        updateReclaimableFromItems()
        nudgeArmed = true
        progress.detail = nil
        phase = .ready
        return report
    }
}
