import Foundation

/// Debug-symbol caches copied off physical devices. Per hardware model, keep
/// the newest OS-version folder plus anything touched recently; delete the
/// rest — symbols re-copy automatically on the next plug-in.
enum DeviceSupportRules {
    struct Record {
        let entry: DiscoveredEntry
        let hardwareModel: String, osVersion: String, osBuild: String
    }

    static func classify(_ entries: [DiscoveredEntry], settings: Settings, now: Date) -> [Item] {
        let records = entries.compactMap { entry -> Record? in
            guard case .deviceSupport(let model, let version, let build) = entry.facts else { return nil }
            return Record(entry: entry, hardwareModel: model, osVersion: version, osBuild: build)
        }

        let newestPerModel = Dictionary(grouping: records, by: \.hardwareModel).compactMapValues { group in
            group.max { VersionOrdering.compare(version: $0.osVersion, build: $0.osBuild,
                                                against: $1.osVersion, build: $1.osBuild) == .orderedAscending }
        }

        return records.compactMap { record in
            guard let path = record.entry.url?.path else { return nil }
            let isNewest = newestPerModel[record.hardwareModel]?.entry.url == record.entry.url
            let isRecent = record.entry.modifiedAt.map {
                !$0.isOlder(thanDays: settings.deviceSupportRecentDays, now: now)
            } ?? false
            guard !isNewest, !isRecent else { return nil }

            return Item(id: Item.ID(category: .deviceSupport, key: path),
                        category: .deviceSupport,
                        title: "\(record.hardwareModel) \(record.osVersion)",
                        detail: record.entry.title,
                        url: record.entry.url,
                        sizeBytes: record.entry.sizeBytes,
                        lastUsedAt: record.entry.modifiedAt,
                        tier: .auto(reason: "superseded symbols — re-copied on next plug-in"),
                        method: .remove(path: path))
        }
    }
}
