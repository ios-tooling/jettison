import Foundation

/// The real inventory: simctl JSON for the simulator ecosystem, filesystem
/// walks (cached) for everything else. Facts only — rules make the decisions.
public struct DiskInventory: InventorySource {
    let locations = XcodeLocations()
    let simctl = SimctlClient()
    let git = GitClient()
    let probe = FileSystemProbe()
    let projectRoots: @Sendable () async -> [URL]

    /// `projectRoots` names the folders to search for old build folders. It's
    /// asked on every scan, so the host can change them at run time.
    public init(projectRoots: @escaping @Sendable () async -> [URL] = { [] }) {
        self.projectRoots = projectRoots
    }

    public func entries(for category: CleanupCategory, settings: Settings,
                        progress: @escaping @Sendable (String) -> Void) async throws -> [DiscoveredEntry] {
        progress("Scanning \(category.title)…")
        switch category {
        case .simulatorRuntimes: return try await runtimeEntries()
        case .simulatorDevices: return try await deviceEntries()
        case .deviceSupport: return await deviceSupportEntries(progress: progress)
        case .derivedData:
            return try await derivedDataEntries(progress: progress)
                + projectBuildEntries(settings: settings, progress: progress)
        case .archives: return await archiveEntries(progress: progress)
        case .downloads: return await downloadEntries(progress: progress)
        case .largeData: return await largeDataEntries(settings: settings, progress: progress)
        case .janitor: return await janitorEntries(progress: progress)
        }
    }
}
