import Foundation

/// Simulator runtime images. Auto-clean: outdated builds, unused past the
/// window, never-used past the grace period — but never the newest installed
/// runtime per platform, and never anything simctl marks undeletable.
enum RuntimeRules {
    struct Record {
        let entry: DiscoveredEntry
        let identifier: String, platform: String, version: String, build: String
        let lastUsedAt: Date?, installedAt: Date?, deletable: Bool
    }

    static func classify(_ entries: [DiscoveredEntry], settings: Settings, now: Date) -> [Item] {
        let records = entries.compactMap { entry -> Record? in
            guard case .runtime(let id, let platform, let version, let build,
                                let lastUsed, let installed, let deletable) = entry.facts else { return nil }
            return Record(entry: entry, identifier: id, platform: platform, version: version,
                          build: build, lastUsedAt: lastUsed, installedAt: installed, deletable: deletable)
        }

        let newestPerPlatform = Dictionary(grouping: records, by: \.platform).compactMapValues { group in
            group.max { VersionOrdering.compare(version: $0.version, build: $0.build,
                                                against: $1.version, build: $1.build) == .orderedAscending }
        }

        return records.compactMap { record in
            guard record.deletable,
                  newestPerPlatform[record.platform]?.identifier != record.identifier,
                  let reason = deletionReason(for: record, in: records, settings: settings, now: now)
            else { return nil }

            return Item(id: Item.ID(category: .simulatorRuntimes, key: record.identifier),
                        category: .simulatorRuntimes,
                        title: "\(record.platform) \(record.version) (\(record.build))",
                        detail: record.entry.title,
                        url: record.entry.url,
                        sizeBytes: record.entry.sizeBytes,
                        lastUsedAt: record.lastUsedAt,
                        tier: .auto(reason: reason),
                        method: .simctlRuntimeDelete(identifier: record.identifier))
        }
    }

    private static func deletionReason(for record: Record, in all: [Record],
                                       settings: Settings, now: Date) -> String? {
        let isOutdated = all.contains {
            $0.platform == record.platform && $0.version == record.version &&
            VersionOrdering.compareBuilds($0.build, record.build) == .orderedDescending
        }
        if isOutdated { return "superseded by a newer \(record.platform) \(record.version) build" }

        if let lastUsed = record.lastUsedAt {
            if lastUsed.isOlder(thanDays: settings.runtimeUnusedDays, now: now) {
                return "unused for over \(settings.runtimeUnusedDays) days"
            }
        } else if record.installedAt?.isOlder(thanDays: settings.runtimeNeverUsedGraceDays, now: now) ?? false {
            return "never used"
        }
        return nil
    }
}
