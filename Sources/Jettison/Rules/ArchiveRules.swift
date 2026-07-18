import Foundation

/// Archives are never auto-cleaned — a shipped build's dSYMs live nowhere
/// else. Review-only, with superseded builds (same app + version, older build)
/// flagged. Deletion goes to the Trash, not straight removal.
enum ArchiveRules {
    struct Record {
        let entry: DiscoveredEntry
        let appName: String, version: String, build: String
    }

    static func classify(_ entries: [DiscoveredEntry], settings: Settings, now: Date) -> [Item] {
        let records = entries.compactMap { entry -> Record? in
            guard case .archive(let app, let version, let build) = entry.facts else { return nil }
            return Record(entry: entry, appName: app, version: version, build: build)
        }

        let newestPerVersion = Dictionary(grouping: records, by: { "\($0.appName)|\($0.version)" })
            .compactMapValues { group in
                group.max { VersionOrdering.compareBuilds($0.build, $1.build) == .orderedAscending }
            }

        return records.compactMap { record in
            guard let path = record.entry.url?.path else { return nil }
            var chips: [SuggestionChip] = []
            let key = "\(record.appName)|\(record.version)"
            if newestPerVersion[key]?.entry.url != record.entry.url {
                chips.append(SuggestionChip(.supersededBuild,
                                            detail: "newer build of \(record.version) exists"))
            }

            return Item(id: Item.ID(category: .archives, key: path),
                        category: .archives,
                        title: "\(record.appName) \(record.version) (\(record.build))",
                        detail: record.entry.title,
                        url: record.entry.url,
                        sizeBytes: record.entry.sizeBytes,
                        lastUsedAt: record.entry.modifiedAt,
                        tier: .review(chips: chips),
                        method: .trash(path: path))
        }
    }
}
