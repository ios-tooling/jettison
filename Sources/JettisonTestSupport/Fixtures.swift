import Foundation
import Jettison

/// Compact builders so tests read as facts, not constructor noise.
public enum Fixtures {
    public static func runtime(identifier: String = UUID().uuidString,
                               platform: String = "iOS", version: String = "18.4",
                               build: String = "22E238", sizeBytes: Int64 = 7_000_000_000,
                               lastUsedAt: Date? = nil, installedAt: Date? = nil,
                               deletable: Bool = true) -> DiscoveredEntry {
        DiscoveredEntry(url: URL(fileURLWithPath: "/images/\(identifier)"),
                        title: "\(platform) \(version)", sizeBytes: sizeBytes,
                        modifiedAt: lastUsedAt,
                        facts: .runtime(identifier: identifier, platform: platform, version: version,
                                        build: build, lastUsedAt: lastUsedAt,
                                        installedAt: installedAt, deletable: deletable))
    }

    public static func deviceSupport(hardware: String = "iPhone13,3", version: String = "18.5",
                                     build: String = "22F76", sizeBytes: Int64 = 5_000_000_000,
                                     modifiedAt: Date? = nil) -> DiscoveredEntry {
        DiscoveredEntry(url: URL(fileURLWithPath: "/support/\(hardware) \(version) (\(build))"),
                        title: "\(hardware) \(version)", sizeBytes: sizeBytes, modifiedAt: modifiedAt,
                        facts: .deviceSupport(hardwareModel: hardware, osVersion: version, osBuild: build))
    }

    public static func derivedData(project: String?, folder: String? = nil,
                                   sizeBytes: Int64 = 2_000_000_000,
                                   modifiedAt: Date? = nil) -> DiscoveredEntry {
        let name = folder ?? "\(project ?? "Shared")-abcdefgh"
        return DiscoveredEntry(url: URL(fileURLWithPath: "/derived/\(name)"), title: name,
                               sizeBytes: sizeBytes, modifiedAt: modifiedAt,
                               facts: .derivedData(projectName: project))
    }

    public static func projectBuild(project: String = "Tools/App", folder: String = ".build",
                                    git: DiscoveredEntry.GitStanding = .ignored,
                                    sizeBytes: Int64 = 1_000_000_000,
                                    modifiedAt: Date? = nil) -> DiscoveredEntry {
        DiscoveredEntry(url: URL(fileURLWithPath: "/projects/\(project)/\(folder)"), title: project,
                        sizeBytes: sizeBytes, modifiedAt: modifiedAt, facts: .projectBuild(git: git))
    }

    public static func device(udid: String = UUID().uuidString, name: String = "iPhone 17",
                              deviceType: String = "iPhone-17", runtime: String = "iOS-26-0",
                              sizeBytes: Int64 = 2_000_000_000, isAvailable: Bool = true,
                              lastBootedAt: Date? = nil) -> DiscoveredEntry {
        DiscoveredEntry(url: URL(fileURLWithPath: "/devices/\(udid)"), title: name,
                        sizeBytes: sizeBytes, modifiedAt: lastBootedAt,
                        facts: .simulatorDevice(udid: udid, deviceType: deviceType,
                                                runtimeIdentifier: runtime,
                                                isAvailable: isAvailable, lastBootedAt: lastBootedAt))
    }

    public static func archive(app: String = "Personily", version: String = "2.4",
                               build: String = "871", sizeBytes: Int64 = 300_000_000,
                               modifiedAt: Date? = nil) -> DiscoveredEntry {
        DiscoveredEntry(url: URL(fileURLWithPath: "/archives/\(app) \(version) \(build).xcarchive"),
                        title: "\(app) \(version) (\(build))", sizeBytes: sizeBytes,
                        modifiedAt: modifiedAt,
                        facts: .archive(appName: app, version: version, build: build))
    }

    public static func download(name: String, sizeBytes: Int64, installer: Bool = false,
                                modifiedAt: Date? = nil) -> DiscoveredEntry {
        DiscoveredEntry(url: URL(fileURLWithPath: "/downloads/\(name)"), title: name,
                        sizeBytes: sizeBytes, modifiedAt: modifiedAt,
                        facts: .file(kind: installer ? .installer : .plain))
    }
}
