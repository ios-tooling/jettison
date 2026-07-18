import Foundation

extension DiskInventory {
    func deviceSupportEntries(progress: @escaping @Sendable (String) -> Void) async -> [DiscoveredEntry] {
        var entries: [DiscoveredEntry] = []
        for root in locations.deviceSupportRoots {
            for folder in probe.children(of: root.url, directoriesOnly: true) {
                guard let parsed = Self.parseDeviceSupportName(folder.lastPathComponent,
                                                               platform: root.platform) else { continue }
                progress("Measuring \(folder.lastPathComponent)…")
                entries.append(DiscoveredEntry(
                    url: folder,
                    title: "\(root.platform) — \(folder.lastPathComponent)",
                    sizeBytes: await probe.allocatedSize(of: folder),
                    modifiedAt: probe.modificationDate(of: folder),
                    facts: .deviceSupport(hardwareModel: parsed.hardware,
                                          osVersion: parsed.version, osBuild: parsed.build)))
            }
        }
        return entries
    }

    /// "iPhone13,3 18.5 (22F76)", "18.5 (22F76)", optionally "… arm64e".
    static func parseDeviceSupportName(_ name: String, platform: String) -> (hardware: String, version: String, build: String)? {
        let tokens = name.split(separator: " ").map(String.init)
        guard let buildIndex = tokens.firstIndex(where: { $0.hasPrefix("(") && $0.hasSuffix(")") }),
              buildIndex > 0 else { return nil }
        let build = String(tokens[buildIndex].dropFirst().dropLast())
        let version = tokens[buildIndex - 1]
        let hardware = tokens.first?.contains(",") == true ? tokens[0] : platform
        return (hardware, version, build)
    }

    func derivedDataEntries(progress: @escaping @Sendable (String) -> Void) async -> [DiscoveredEntry] {
        var entries: [DiscoveredEntry] = []
        let sharedCaches = ["ModuleCache.noindex", "SDKStatCaches.noindex",
                            "SymbolCache", "CompilationCache.noindex"]
        for folder in probe.children(of: locations.derivedData, directoriesOnly: true) {
            let name = folder.lastPathComponent
            progress("Measuring \(name)…")
            let size = await probe.allocatedSize(of: folder)
            let modified = probe.modificationDate(of: folder)

            if sharedCaches.contains(name) {
                guard size >= 100_000_000 else { continue }
                entries.append(DiscoveredEntry(url: folder, title: name, sizeBytes: size,
                                               modifiedAt: modified, facts: .derivedData(projectName: nil)))
            } else if let dashIndex = name.lastIndex(of: "-"), dashIndex > name.startIndex {
                let project = String(name[name.startIndex..<dashIndex])
                entries.append(DiscoveredEntry(url: folder, title: name, sizeBytes: size,
                                               modifiedAt: modified,
                                               facts: .derivedData(projectName: project)))
            }
        }
        return entries
    }

    func archiveEntries(progress: @escaping @Sendable (String) -> Void) async -> [DiscoveredEntry] {
        var entries: [DiscoveredEntry] = []
        for dayFolder in probe.children(of: locations.archives, directoriesOnly: true) {
            for archive in probe.children(of: dayFolder, directoriesOnly: true)
            where archive.pathExtension == "xcarchive" {
                progress("Measuring \(archive.lastPathComponent)…")
                let info = Self.archiveInfo(at: archive)
                entries.append(DiscoveredEntry(
                    url: archive,
                    title: archive.deletingPathExtension().lastPathComponent,
                    sizeBytes: await probe.allocatedSize(of: archive),
                    modifiedAt: probe.modificationDate(of: archive),
                    facts: .archive(appName: info.name, version: info.version, build: info.build)))
            }
        }
        return entries
    }

    static func archiveInfo(at url: URL) -> (name: String, version: String, build: String) {
        let fallbackName = url.deletingPathExtension().lastPathComponent
            .components(separatedBy: " ").first ?? "Unknown"
        guard let data = try? Data(contentsOf: url.appendingPathComponent("Info.plist")),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else { return (fallbackName, "?", "?") }
        let properties = plist["ApplicationProperties"] as? [String: Any]
        return (plist["Name"] as? String ?? fallbackName,
                properties?["CFBundleShortVersionString"] as? String ?? "?",
                properties?["CFBundleVersion"] as? String ?? "?")
    }
}
