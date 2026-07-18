import Foundation

/// The real inventory: simctl JSON for the simulator ecosystem, filesystem
/// walks (cached) for everything else. Facts only — rules make the decisions.
public struct DiskInventory: InventorySource {
    let locations = XcodeLocations()
    let simctl = SimctlClient()
    let probe = FileSystemProbe()

    public init() {}

    public func entries(for category: CleanupCategory, settings: Settings,
                        progress: @escaping @Sendable (String) -> Void) async throws -> [DiscoveredEntry] {
        progress("Scanning \(category.title)…")
        switch category {
        case .simulatorRuntimes: return try await runtimeEntries()
        case .simulatorDevices: return try await deviceEntries()
        case .deviceSupport: return await deviceSupportEntries(progress: progress)
        case .derivedData: return await derivedDataEntries(progress: progress)
        case .archives: return await archiveEntries(progress: progress)
        case .downloads: return await downloadEntries(progress: progress)
        case .largeData: return await largeDataEntries(settings: settings, progress: progress)
        case .janitor: return await janitorEntries(progress: progress)
        }
    }
}
