import Foundation

extension DiskInventory {
    private static let installerExtensions: Set<String> = ["dmg", "pkg", "xip"]

    func downloadEntries(progress: @escaping @Sendable (String) -> Void) async -> [DiscoveredEntry] {
        var entries: [DiscoveredEntry] = []
        for item in probe.children(of: locations.downloads) {
            progress("Measuring \(item.lastPathComponent)…")
            let kind: DiscoveredEntry.FileKind =
                Self.installerExtensions.contains(item.pathExtension.lowercased()) ? .installer : .plain
            entries.append(DiscoveredEntry(
                url: item,
                title: item.lastPathComponent,
                sizeBytes: await probe.allocatedSize(of: item),
                modifiedAt: probe.modificationDate(of: item),
                facts: .file(kind: kind)))
        }
        return entries
    }

    func largeDataEntries(settings: Settings,
                          progress: @escaping @Sendable (String) -> Void) async -> [DiscoveredEntry] {
        var entries: [DiscoveredEntry] = []

        for folder in probe.children(of: locations.caches, directoriesOnly: true)
        where !locations.isOwnedCachesEntry(folder) {
            progress("Measuring \(folder.lastPathComponent)…")
            let size = await probe.allocatedSize(of: folder)
            guard size >= settings.largeDataMinimumBytes else { continue }
            entries.append(DiscoveredEntry(
                url: folder,
                title: folder.lastPathComponent,
                sizeBytes: size,
                modifiedAt: probe.modificationDate(of: folder),
                facts: .file(kind: .plain)))
        }

        for cache in locations.namedDevCaches {
            guard FileManager.default.fileExists(atPath: cache.url.path) else { continue }
            progress("Measuring \(cache.name) cache…")
            let size = await probe.allocatedSize(of: cache.url)
            guard size >= settings.largeDataMinimumBytes else { continue }
            entries.append(DiscoveredEntry(
                url: cache.url,
                title: "\(cache.name) cache",
                sizeBytes: size,
                modifiedAt: probe.modificationDate(of: cache.url),
                facts: .file(kind: .devCache(name: cache.name))))
        }
        return entries
    }
}
