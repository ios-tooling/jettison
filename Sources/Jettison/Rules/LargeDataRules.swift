import Foundation

/// Anonymous large folders in ~/Library/Caches plus named dev caches
/// (Homebrew, npm, …). Always review-tier — the scanner can't know what's
/// precious. Caches are regenerable, so removal is direct.
enum LargeDataRules {
    static func classify(_ entries: [DiscoveredEntry], settings: Settings, now: Date) -> [Item] {
        entries.compactMap { entry in
            guard case .file(let kind) = entry.facts,
                  entry.sizeBytes >= settings.largeDataMinimumBytes,
                  let path = entry.url?.path else { return nil }

            var chips: [SuggestionChip] = []
            if case .devCache(let name) = kind {
                chips.append(SuggestionChip(.devCache, detail: name))
            }
            if entry.modifiedAt?.isOlder(thanDays: 90, now: now) ?? false {
                chips.append(SuggestionChip(.stale))
            }

            return Item(id: Item.ID(category: .largeData, key: path),
                        category: .largeData,
                        title: entry.title,
                        detail: path,
                        url: entry.url,
                        sizeBytes: entry.sizeBytes,
                        lastUsedAt: entry.modifiedAt,
                        tier: .review(chips: chips),
                        method: .remove(path: path))
        }
    }
}
