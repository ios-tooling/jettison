import Foundation

/// The free wins: regenerable caches, orphaned dyld caches, the append-only
/// CoreSimulator log (truncated in place — the service holds it open), plus
/// review-tier build-cache levers like the SwiftPM cache.
enum JanitorRules {
    static func classify(_ entries: [DiscoveredEntry], settings: Settings, now: Date) -> [Item] {
        entries.compactMap { entry in
            guard let path = entry.url?.path else { return nil }

            switch entry.facts {
            case .cache:
                return item(entry, path: path, tier: .auto(reason: "regenerable cache"),
                            method: .remove(path: path))

            case .orphanedDyldCache:
                return item(entry, path: path,
                            tier: .auto(reason: "dyld cache for a removed runtime"),
                            method: .remove(path: path))

            case .logFile(let heldOpen):
                guard entry.sizeBytes >= settings.logTruncationMinimumBytes else { return nil }
                return item(entry, path: path,
                            tier: .auto(reason: "append-only log"),
                            method: heldOpen ? .truncateInPlace(path: path) : .remove(path: path))

            case .file(.buildCacheLever(let name)):
                return item(entry, path: path,
                            tier: .review(chips: [SuggestionChip(.buildCacheLever, detail: name)]),
                            method: .remove(path: path))

            default:
                return nil
            }
        }
    }

    private static func item(_ entry: DiscoveredEntry, path: String,
                             tier: Item.Tier, method: DeletionMethod) -> Item {
        Item(id: Item.ID(category: .janitor, key: path),
             category: .janitor,
             title: entry.title,
             detail: path,
             url: entry.url,
             sizeBytes: entry.sizeBytes,
             lastUsedAt: entry.modifiedAt,
             tier: tier,
             method: method)
    }
}
