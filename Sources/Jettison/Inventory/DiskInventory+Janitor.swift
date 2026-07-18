import Foundation

extension DiskInventory {
    func janitorEntries(progress: @escaping @Sendable (String) -> Void) async -> [DiscoveredEntry] {
        var entries: [DiscoveredEntry] = []
        progress("Sweeping caches…")

        for url in wholesaleCacheTargets() where FileManager.default.fileExists(atPath: url.path) {
            let size = await probe.allocatedSize(of: url)
            guard size > 0 else { continue }
            entries.append(cacheEntry(url, size: size))
        }

        entries.append(contentsOf: await staleDocumentationCaches())
        entries.append(contentsOf: encodedTwinDirectories())

        for orphan in await DyldCacheFinder().orphanedCacheDirectories() {
            entries.append(DiscoveredEntry(url: orphan, title: "dyld cache — \(orphan.lastPathComponent)",
                                           sizeBytes: await probe.allocatedSize(of: orphan),
                                           modifiedAt: probe.modificationDate(of: orphan),
                                           facts: .orphanedDyldCache))
        }

        entries.append(contentsOf: await orphanedSimulatorLogs())

        let log = locations.coreSimulatorLog
        if FileManager.default.fileExists(atPath: log.path) {
            entries.append(DiscoveredEntry(url: log, title: "CoreSimulator.log",
                                           sizeBytes: probe.fileSize(of: log),
                                           modifiedAt: probe.modificationDate(of: log),
                                           facts: .logFile(heldOpen: true)))
        }

        entries.append(contentsOf: await buildCacheLevers())
        return entries
    }

    private func wholesaleCacheTargets() -> [URL] {
        var targets = [locations.previews.appendingPathComponent("Simulator Devices"),
                       locations.previews.appendingPathComponent("Simulator%20Devices"),
                       locations.xcpgDevices,
                       locations.userCoreSimulatorCaches]
        targets.append(contentsOf: probe.children(of: locations.caches, directoriesOnly: true)
            .filter { $0.lastPathComponent.hasPrefix("com.apple.dt.") })
        return targets
    }

    private func staleDocumentationCaches() async -> [DiscoveredEntry] {
        let versionDirs = probe.children(of: locations.documentationCache, directoriesOnly: true)
            .flatMap { probe.children(of: $0, directoriesOnly: true) }
        guard versionDirs.count > 1 else { return [] }
        let newest = versionDirs.max { (probe.modificationDate(of: $0) ?? .distantPast)
            < (probe.modificationDate(of: $1) ?? .distantPast) }
        var entries: [DiscoveredEntry] = []
        for dir in versionDirs where dir != newest {
            entries.append(cacheEntry(dir, size: await probe.allocatedSize(of: dir),
                                      titlePrefix: "Documentation cache "))
        }
        return entries
    }

    private func encodedTwinDirectories() -> [DiscoveredEntry] {
        probe.children(of: locations.userData, directoriesOnly: true)
            .filter { $0.lastPathComponent.contains("%20") }
            .map { DiscoveredEntry(url: $0, title: "\($0.lastPathComponent) (path-encoding bug)",
                                   sizeBytes: probe.fileSize(of: $0),
                                   modifiedAt: probe.modificationDate(of: $0),
                                   facts: .cache) }
    }

    private func orphanedSimulatorLogs() async -> [DiscoveredEntry] {
        guard let devices = try? await simctl.devices() else { return [] }
        let liveUDIDs = Set(devices.values.flatMap { $0 }.map { $0.udid.lowercased() })
        var entries: [DiscoveredEntry] = []
        for dir in probe.children(of: locations.coreSimulatorLogs, directoriesOnly: true) {
            let name = dir.lastPathComponent
            guard UUID(uuidString: name) != nil, !liveUDIDs.contains(name.lowercased()) else { continue }
            entries.append(cacheEntry(dir, size: await probe.allocatedSize(of: dir),
                                      titlePrefix: "Logs for removed device "))
        }
        return entries
    }

    private func buildCacheLevers() async -> [DiscoveredEntry] {
        var levers: [(name: String, url: URL)] = [("SwiftPM cache", locations.swiftPMCache),
                                                  ("Exported products", locations.products)]
        for root in [locations.userToolchains, XcodeLocations.systemToolchains] {
            levers.append(contentsOf: probe.children(of: root, directoriesOnly: true)
                .map { ("Toolchain", $0) })
        }
        var entries: [DiscoveredEntry] = []
        for lever in levers where FileManager.default.fileExists(atPath: lever.url.path) {
            let size = await probe.allocatedSize(of: lever.url)
            guard size > 0 else { continue }
            entries.append(DiscoveredEntry(url: lever.url,
                                           title: lever.url.lastPathComponent,
                                           sizeBytes: size,
                                           modifiedAt: probe.modificationDate(of: lever.url),
                                           facts: .file(kind: .buildCacheLever(name: lever.name))))
        }
        return entries
    }

    private func cacheEntry(_ url: URL, size: Int64, titlePrefix: String = "") -> DiscoveredEntry {
        DiscoveredEntry(url: url, title: titlePrefix + url.lastPathComponent, sizeBytes: size,
                        modifiedAt: probe.modificationDate(of: url), facts: .cache)
    }
}
