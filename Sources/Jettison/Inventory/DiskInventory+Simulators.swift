import Foundation

extension DiskInventory {
    func runtimeEntries() async throws -> [DiscoveredEntry] {
        async let runtimeImages = simctl.runtimeImages()
        async let simulatorDevices = simctl.devices()
        let (images, devices) = try await (runtimeImages, simulatorDevices)
        let deviceUsage = devices.mapValues { devices in
            devices.compactMap { SimctlClient.parseDate($0.lastBootedAt) }.max()
        }

        return images.map { identifier, image in
            let installedAt = image.path.flatMap {
                try? FileManager.default.attributesOfItem(atPath: $0)[.creationDate] as? Date
            }
            let runtimeIdentifier = image.runtimeIdentifier
            let lastUsedAt = runtimeIdentifier.flatMap { runtime in
                // If devices exist, their boot history is the best evidence
                // that this runtime actually ran. Runtime-image lastUsedAt can
                // merely record installation or mounting.
                devices[runtime] == nil
                    ? SimctlClient.parseDate(image.lastUsedAt)
                    : deviceUsage[runtime] ?? nil
            }
            return DiscoveredEntry(
                url: image.path.map { URL(fileURLWithPath: $0) },
                title: image.runtimeIdentifier?.components(separatedBy: ".").last ?? identifier,
                sizeBytes: image.sizeBytes ?? 0,
                modifiedAt: lastUsedAt,
                facts: .runtime(identifier: identifier,
                                platform: image.platformName,
                                version: image.version ?? "?",
                                build: image.build ?? "?",
                                lastUsedAt: lastUsedAt,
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
