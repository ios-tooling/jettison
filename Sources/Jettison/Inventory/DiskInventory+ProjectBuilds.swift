import Foundation

extension DiskInventory {
    private struct BuildFolder: Sendable {
        let url: URL
        /// The containing folder, relative to the search root.
        let project: String
    }

    private static let buildFolderNames: Set<String> = ["build", ".build", "DerivedData"]
    private static let concurrentMeasurements = 4

    /// Build folders inside the host's project folders whose contents are all
    /// older than the stale window, each with what git says about it.
    func projectBuildEntries(settings: Settings,
                             progress: @escaping @Sendable (String) -> Void) async throws -> [DiscoveredEntry] {
        let cutoff = Date(timeIntervalSinceNow: -Double(settings.derivedDataStaleDays) * 86_400)
        var waiting = try await buildFolders().makeIterator()

        return try await withThrowingTaskGroup(of: DiscoveredEntry?.self) { group in
            func measureNext() {
                guard let folder = waiting.next() else { return }
                group.addTask {
                    progress("Measuring \(folder.project)/\(folder.url.lastPathComponent)…")
                    return try await entry(for: folder, cutoff: cutoff)
                }
            }

            for _ in 0..<Self.concurrentMeasurements { measureNext() }
            var entries: [DiscoveredEntry] = []
            while let entry = try await group.next() {
                if let entry { entries.append(entry) }
                measureNext()
            }
            return entries
        }
    }

    private func buildFolders() async throws -> [BuildFolder] {
        // Roots may overlap, or hold the Xcode folder derivedDataEntries covers.
        var seen: Set<String> = [locations.derivedData.path]
        var folders: [BuildFolder] = []
        for root in await projectRoots() {
            for url in try probe.directories(named: Self.buildFolderNames, under: root)
            where seen.insert(url.path).inserted {
                let relative = url.deletingLastPathComponent().pathComponents
                    .dropFirst(root.pathComponents.count).joined(separator: "/")
                folders.append(BuildFolder(url: url, project: relative.isEmpty ? root.lastPathComponent : relative))
            }
        }
        return folders
    }

    private func entry(for folder: BuildFolder, cutoff: Date) async throws -> DiscoveredEntry? {
        guard let tree = try await probe.staleTree(at: folder.url, cutoff: cutoff) else { return nil }
        return DiscoveredEntry(url: folder.url, title: folder.project, sizeBytes: tree.size,
                               modifiedAt: tree.newest,
                               facts: .projectBuild(git: await git.standing(of: folder.url)))
    }
}
