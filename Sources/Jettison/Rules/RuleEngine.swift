import Foundation

/// Pure dispatch: facts in, decisions out. This is the unit-test surface —
/// no disk, no tools, injectable clock.
enum RuleEngine {
    static func items(for category: CleanupCategory, entries: [DiscoveredEntry],
                      settings: Settings, now: Date) -> [Item] {
        let items = switch category {
        case .simulatorRuntimes: RuntimeRules.classify(entries, settings: settings, now: now)
        case .deviceSupport: DeviceSupportRules.classify(entries, settings: settings, now: now)
        case .derivedData: DerivedDataRules.classify(entries, settings: settings, now: now)
            + ProjectBuildRules.classify(entries, settings: settings, now: now)
        case .simulatorDevices: SimulatorDeviceRules.classify(entries, settings: settings, now: now)
        case .archives: ArchiveRules.classify(entries, settings: settings, now: now)
        case .downloads: DownloadsRules.classify(entries, settings: settings, now: now)
        case .largeData: LargeDataRules.classify(entries, settings: settings, now: now)
        case .janitor: JanitorRules.classify(entries, settings: settings, now: now)
        }
        return items.sorted { $0.sizeBytes > $1.sizeBytes }
    }
}
