import Foundation

/// Per-project build folders auto-clean by age, duplicate-hash folders for the
/// same project keep only the newest, and shared caches (ModuleCache & friends)
/// are review-tier levers — free space now, slower next build.
enum DerivedDataRules {
    static func classify(_ entries: [DiscoveredEntry], settings: Settings, now: Date) -> [Item] {
        var items: [Item] = []
        var projectFolders: [String: [DiscoveredEntry]] = [:]

        for entry in entries {
            guard case .derivedData(let projectName) = entry.facts else { continue }
            if let projectName {
                projectFolders[projectName, default: []].append(entry)
            } else if let path = entry.url?.path {
                items.append(Item(id: Item.ID(category: .derivedData, key: path),
                                  category: .derivedData,
                                  title: entry.title,
                                  detail: "shared build cache — rebuilt at some cost to the next builds",
                                  url: entry.url,
                                  sizeBytes: entry.sizeBytes,
                                  lastUsedAt: entry.modifiedAt,
                                  tier: .review(chips: [SuggestionChip(.buildCacheLever)]),
                                  method: .remove(path: path)))
            }
        }

        for (project, folders) in projectFolders {
            let newest = folders.max { ($0.modifiedAt ?? .distantPast) < ($1.modifiedAt ?? .distantPast) }
            for entry in folders {
                guard let path = entry.url?.path else { continue }
                let reason: String?
                if folders.count > 1, entry.url != newest?.url {
                    reason = "duplicate build folder for \(project)"
                } else if entry.modifiedAt?.isOlder(thanDays: settings.derivedDataStaleDays, now: now) ?? false {
                    reason = "no builds in \(settings.derivedDataStaleDays)+ days"
                } else {
                    reason = nil
                }
                guard let reason else { continue }
                items.append(Item(id: Item.ID(category: .derivedData, key: path),
                                  category: .derivedData,
                                  title: project,
                                  detail: entry.title,
                                  url: entry.url,
                                  sizeBytes: entry.sizeBytes,
                                  lastUsedAt: entry.modifiedAt,
                                  tier: .auto(reason: reason),
                                  method: .remove(path: path)))
            }
        }
        return items
    }
}
