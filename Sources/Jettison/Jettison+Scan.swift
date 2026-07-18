import Foundation

extension Jettison {
    public func scan() async {
        await scan(settings.enabledCategories)
    }

    public func scan(_ subset: Set<CleanupCategory>) async {
        guard phase == .idle || phase == .ready, !subset.isEmpty else { return }
        phase = .scanning
        progress = ScanProgress()
        progress.totalCategories = subset.count
        for category in subset { self[category].begin() }

        let task = Task { await self.runScan(subset) }
        scanTask = task
        await task.value
    }

    public func cancelScan() {
        scanTask?.cancel()
    }

    private func runScan(_ subset: Set<CleanupCategory>) async {
        let inventory = self.inventory
        let settings = self.settings
        let clock = self.now

        await withTaskGroup(of: (CleanupCategory, Result<[Item], any Error>).self) { group in
            for category in subset {
                group.addTask {
                    do {
                        let entries = try await inventory.entries(for: category, settings: settings) { detail in
                            Task { @MainActor in self.progress.detail = detail }
                        }
                        try Task.checkCancellation()
                        let items = RuleEngine.items(for: category, entries: entries,
                                                     settings: settings, now: clock())
                        return (category, .success(items))
                    } catch {
                        return (category, .failure(error))
                    }
                }
            }

            for await (category, result) in group {
                finishCategory(category, result: result)
            }
        }
        finishScan(subset)
    }

    private func finishCategory(_ category: CleanupCategory, result: Result<[Item], any Error>) {
        switch result {
        case .success(let items):
            self[category].finish(items: items, at: now())
        case .failure(let error) where error is CancellationError:
            self[category].settle()
        case .failure(let error):
            self[category].fail(error.localizedDescription)
        }
        progress.completedCategories += 1
        progress.currentCategory = category
    }

    private func finishScan(_ subset: Set<CleanupCategory>) {
        let validIDs = Set(categories.flatMap(\.items).map(\.id))
        approved.formIntersection(validIDs)
        updateReclaimableFromItems()
        lastEstimateAt = now()
        rearmNudgeIfNeeded()
        phase = .ready
        progress.detail = nil
    }
}
