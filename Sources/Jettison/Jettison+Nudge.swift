import Foundation

extension Jettison {
    /// Starts the background estimate loop at `settings.nudgeIntervalHours`.
    /// The estimate never touches the visible item lists — it only refreshes
    /// `reclaimableBytes` and fires `onNudge` across the threshold.
    public func startNudge() {
        stopNudge()
        nudgeTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                await self.estimateNow()
                let hours = self.settings.nudgeIntervalHours
                try? await Task.sleep(for: .seconds(max(1, hours) * 3600))
            }
        }
    }

    public func stopNudge() {
        nudgeTask?.cancel()
        nudgeTask = nil
    }

    /// One cheap estimate pass now — also the refresh-on-wake hook.
    public func estimateNow() async {
        guard phase == .idle || phase == .ready else { return }
        let inventory = self.inventory
        let settings = self.settings
        let clock = self.now
        let currentApprovals = approved
        let currentExclusions = excluded

        let estimate = await Task.detached(priority: .utility) { () -> Int64 in
            var total: Int64 = 0
            for category in settings.enabledCategories {
                guard let entries = try? await inventory.entries(for: category, settings: settings,
                                                                 progress: { _ in }) else { continue }
                let items = RuleEngine.items(for: category, entries: entries,
                                             settings: settings, now: clock())
                total += items.filter {
                    ($0.isAuto || currentApprovals.contains($0.id)) && !currentExclusions.contains($0.id)
                }
                .reduce(0) { $0 + $1.sizeBytes }
            }
            return total
        }.value

        guard phase == .idle || phase == .ready else { return }
        reclaimableBytes = estimate
        lastEstimateAt = now()
        rearmNudgeIfNeeded()
        if estimate >= settings.nudgeThresholdBytes, nudgeArmed {
            nudgeArmed = false
            onNudge?(estimate)
        }
    }

    func rearmNudgeIfNeeded() {
        if reclaimableBytes < settings.nudgeThresholdBytes { nudgeArmed = true }
    }
}
