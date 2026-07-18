import Foundation

/// A raw fact gathered during inventory — no decisions attached. Rules turn
/// lists of these into `Item`s. Tests fabricate them freely.
public struct DiscoveredEntry: Sendable, Hashable {
    public enum FileKind: Sendable, Hashable {
        case plain
        case installer
        case devCache(name: String)
        case buildCacheLever(name: String)
    }

    public enum Facts: Sendable, Hashable {
        case runtime(identifier: String, platform: String, version: String, build: String,
                     lastUsedAt: Date?, installedAt: Date?, deletable: Bool)
        case deviceSupport(hardwareModel: String, osVersion: String, osBuild: String)
        case derivedData(projectName: String?)
        case simulatorDevice(udid: String, deviceType: String, runtimeIdentifier: String,
                             isAvailable: Bool, lastBootedAt: Date?)
        case archive(appName: String, version: String, build: String)
        case file(kind: FileKind)
        case cache
        case logFile(heldOpen: Bool)
        case orphanedDyldCache
    }

    public var url: URL?
    public var title: String
    public var sizeBytes: Int64
    public var modifiedAt: Date?
    public var facts: Facts

    public init(url: URL? = nil, title: String, sizeBytes: Int64,
                modifiedAt: Date? = nil, facts: Facts) {
        self.url = url
        self.title = title
        self.sizeBytes = sizeBytes
        self.modifiedAt = modifiedAt
        self.facts = facts
    }
}
