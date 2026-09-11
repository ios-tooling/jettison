import Foundation

/// Debug-symbol caches copied off physical devices. Per hardware model, keep
/// the newest build of each OS version, plus recently touched older versions;
/// delete the rest — symbols re-copy automatically on the next plug-in.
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
        let newestPerModelAndVersion = Dictionary(grouping: records) {
            "\($0.hardwareModel)\u{0}\($0.osVersion)"
        }.compactMapValues { group in
            group.max { VersionOrdering.compare(version: $0.osVersion, build: $0.osBuild,
                                                against: $1.osVersion, build: $1.osBuild) == .orderedAscending }
        }

        return records.compactMap { record in
            guard let path = record.entry.url?.path else { return nil }
            let isNewest = newestPerModel[record.hardwareModel]?.entry.url == record.entry.url
            let modelAndVersion = "\(record.hardwareModel)\u{0}\(record.osVersion)"
            let isSupersededBuild = newestPerModelAndVersion[modelAndVersion]?.entry.url != record.entry.url
            let isRecent = record.entry.modifiedAt.map {
                !$0.isOlder(thanDays: settings.deviceSupportRecentDays, now: now)
            } ?? false
            guard !isNewest, isSupersededBuild || !isRecent else { return nil }

            let reason = isSupersededBuild
                ? "superseded build for \(record.osVersion) — re-copied on next plug-in"
                : "superseded symbols — re-copied on next plug-in"

            return Item(id: Item.ID(category: .deviceSupport, key: path),
                        category: .deviceSupport,
                        title: "\(record.hardwareModel) \(record.osVersion)",
                        detail: record.entry.title,
                        url: record.entry.url,
                        sizeBytes: record.entry.sizeBytes,
                        lastUsedAt: record.entry.modifiedAt,
                        tier: .auto(reason: reason),
                        method: .remove(path: path))
        }
    }
}
