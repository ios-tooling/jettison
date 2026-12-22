import Foundation

/// Old build folders inside project folders. The name alone proves nothing, so
/// only the ones git ignores auto-clean; tracked files, and folders sitting
/// inside something else git ignores (a virtualenv, .next), are never offered.
enum ProjectBuildRules {
    static func classify(_ entries: [DiscoveredEntry], settings: Settings, now: Date) -> [Item] {
        let cutoff = now.addingTimeInterval(-Double(settings.derivedDataStaleDays) * 86_400)
        return entries.compactMap { entry in
            guard case .projectBuild(let git) = entry.facts, let url = entry.url,
                  entry.modifiedAt?.isOlder(thanDays: settings.derivedDataStaleDays, now: now) ?? false
            else { return nil }

            let tier: Item.Tier
            switch git {
            case .tracked, .insideIgnored:
                return nil
            case .ignored:
                tier = .auto(reason: "untouched for \(settings.derivedDataStaleDays)+ days")
            case .unconfirmed:
                tier = .review(chips: [SuggestionChip(.stale, detail: "not known to be ignored by git")])
            }

            return Item(id: Item.ID(category: .derivedData, key: url.path),
                        category: .derivedData,
                        title: entry.title,
                        detail: url.lastPathComponent,
                        url: url,
                        sizeBytes: entry.sizeBytes,
                        lastUsedAt: entry.modifiedAt,
                        tier: tier,
                        method: .removeIfUntouched(path: url.path, since: cutoff))
        }
    }
}
