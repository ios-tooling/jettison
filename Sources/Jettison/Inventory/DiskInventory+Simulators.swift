import Foundation

extension DiskInventory {
    func runtimeEntries() async throws -> [DiscoveredEntry] {
        try await simctl.runtimeImages().map { identifier, image in
            let installedAt = image.path.flatMap {
                try? FileManager.default.attributesOfItem(atPath: $0)[.creationDate] as? Date
            }
            return DiscoveredEntry(
                url: image.path.map { URL(fileURLWithPath: $0) },
                title: image.runtimeIdentifier?.components(separatedBy: ".").last ?? identifier,
                sizeBytes: image.sizeBytes ?? 0,
                modifiedAt: SimctlClient.parseDate(image.lastUsedAt),
                facts: .runtime(identifier: identifier,
                                platform: image.platformName,
                                version: image.version ?? "?",
                                build: image.build ?? "?",
                                lastUsedAt: SimctlClient.parseDate(image.lastUsedAt),
                                installedAt: installedAt,
                                deletable: image.deletable ?? false))
        }
    }

    func deviceEntries() async throws -> [DiscoveredEntry] {
        try await simctl.devices().flatMap { runtimeIdentifier, devices in
            devices.map { device in
                let runtimeName = runtimeIdentifier.components(separatedBy: ".").last ?? runtimeIdentifier
                return DiscoveredEntry(
                    url: device.dataPath.map { URL(fileURLWithPath: $0) },
                    title: "\(device.name) — \(runtimeName.replacingOccurrences(of: "-", with: " "))",
                    sizeBytes: device.dataPathSize ?? 0,
                    modifiedAt: SimctlClient.parseDate(device.lastBootedAt),
                    facts: .simulatorDevice(udid: device.udid,
                                            deviceType: device.deviceTypeIdentifier ?? "unknown",
                                            runtimeIdentifier: runtimeIdentifier,
                                            isAvailable: device.isAvailable ?? true,
                                            lastBootedAt: SimctlClient.parseDate(device.lastBootedAt)))
            }
        }
    }
}
