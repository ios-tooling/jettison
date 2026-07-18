import Foundation

/// User files — review-only, surfaced by size. Age alone never surfaces an
/// item; it only decorates. Deletion goes to the Trash.
enum DownloadsRules {
    static func classify(_ entries: [DiscoveredEntry], settings: Settings, now: Date) -> [Item] {
        entries.compactMap { entry in
            guard case .file(let kind) = entry.facts,
                  entry.sizeBytes >= settings.downloadsMinimumBytes,
                  let path = entry.url?.path else { return nil }

            var chips: [SuggestionChip] = []
            if case .installer = kind {
                chips.append(SuggestionChip(.installer, detail: "probably done with it"))
            }
            if entry.modifiedAt?.isOlder(thanDays: settings.downloadsStaleDays, now: now) ?? false {
                chips.append(SuggestionChip(.stale))
            }

            return Item(id: Item.ID(category: .downloads, key: path),
                        category: .downloads,
                        title: entry.title,
                        url: entry.url,
                        sizeBytes: entry.sizeBytes,
                        lastUsedAt: entry.modifiedAt,
                        tier: .review(chips: chips),
                        method: .trash(path: path))
        }
    }
}
