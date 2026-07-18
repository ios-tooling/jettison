import Foundation

/// Device data is user state, so almost everything here is review-tier. The
/// one crisp rule: devices whose runtime is gone are pure garbage.
enum SimulatorDeviceRules {
    struct Record {
        let entry: DiscoveredEntry
        let udid: String, deviceType: String, runtimeIdentifier: String
        let isAvailable: Bool
        let lastBootedAt: Date?
    }

    static func classify(_ entries: [DiscoveredEntry], settings: Settings, now: Date) -> [Item] {
        let records = entries.compactMap { entry -> Record? in
            guard case .simulatorDevice(let udid, let type, let runtime,
                                        let available, let booted) = entry.facts else { return nil }
            return Record(entry: entry, udid: udid, deviceType: type, runtimeIdentifier: runtime,
                          isAvailable: available, lastBootedAt: booted)
        }

        let newestPerPair = Dictionary(grouping: records, by: { "\($0.deviceType)|\($0.runtimeIdentifier)" })
            .compactMapValues { group in
                group.max { ($0.lastBootedAt ?? .distantPast) < ($1.lastBootedAt ?? .distantPast) }
            }

        return records.compactMap { record in
            if !record.isAvailable {
                return item(for: record, tier: .auto(reason: "runtime removed — data unusable"))
            }

            var chips: [SuggestionChip] = []
            if record.lastBootedAt == nil {
                chips.append(SuggestionChip(.neverUsed))
            } else if record.lastBootedAt?.isOlder(thanDays: settings.deviceStaleDays, now: now) ?? false {
                chips.append(SuggestionChip(.stale))
            }
            let pairKey = "\(record.deviceType)|\(record.runtimeIdentifier)"
            if newestPerPair[pairKey]?.udid != record.udid {
                chips.append(SuggestionChip(.duplicateDevice))
            }

            let isBigEnough = record.entry.sizeBytes >= settings.deviceReviewMinimumBytes
            guard isBigEnough || !chips.isEmpty else { return nil }
            guard isBigEnough || chips.contains(where: { $0.kind != .neverUsed }) else { return nil }

            return item(for: record, tier: .review(chips: chips))
        }
    }

    private static func item(for record: Record, tier: Item.Tier) -> Item {
        Item(id: Item.ID(category: .simulatorDevices, key: record.udid),
             category: .simulatorDevices,
             title: record.entry.title,
             detail: record.runtimeIdentifier.components(separatedBy: ".").last,
             url: record.entry.url,
             sizeBytes: record.entry.sizeBytes,
             lastUsedAt: record.lastBootedAt,
             tier: tier,
             method: .simctlDeviceDelete(udid: record.udid))
    }
}
