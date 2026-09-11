import Foundation

/// Typed access to the two simctl JSON inventories Jettison reads.
struct SimctlClient: Sendable {
    static let xcrun = "/usr/bin/xcrun"

    struct RuntimeImage: Decodable {
        var build: String?
        var version: String?
        var runtimeIdentifier: String?
        var platformIdentifier: String?
        var sizeBytes: Int64?
        var deletable: Bool?
        var lastUsedAt: String?
        var path: String?
        var state: String?

        var platformName: String {
            let identifier = runtimeIdentifier ?? platformIdentifier ?? ""
            for platform in ["iOS", "watchOS", "tvOS", "xrOS", "visionOS"] where identifier.contains(platform) {
                return platform
            }
            return "Unknown"
        }
    }

    struct Device: Decodable {
        var udid: String
        var name: String
        var isAvailable: Bool?
        var dataPath: String?
        var dataPathSize: Int64?
        var lastBootedAt: String?
        var deviceTypeIdentifier: String?
    }

    /// Keyed by the image UUID — the identifier `simctl runtime delete` takes.
    func runtimeImages() async throws -> [String: RuntimeImage] {
        let output = try await ProcessRunner.runChecked(Self.xcrun, ["simctl", "runtime", "list", "-j"])
        return try JSONDecoder().decode([String: RuntimeImage].self, from: output.stdout)
    }

    /// Keyed by runtime identifier.
    func devices() async throws -> [String: [Device]] {
        struct DeviceList: Decodable { var devices: [String: [Device]] }
        let output = try await ProcessRunner.runChecked(Self.xcrun, ["simctl", "list", "devices", "-j"])
        var devices = try JSONDecoder().decode(DeviceList.self, from: output.stdout).devices
        for runtime in devices.keys {
            devices[runtime] = devices[runtime]?.map { device in
                guard device.lastBootedAt == nil,
                      let date = Self.persistedLastUsedAt(for: device.udid) else { return device }
                var enriched = device
                enriched.lastBootedAt = ISO8601DateFormatter().string(from: date)
                return enriched
            }
        }
        return devices
    }

    /// Recent simctl versions omit `lastBootedAt` from device-list JSON but
    /// persist the equivalent `lastUsedAt` value in each device's plist.
    private static func persistedLastUsedAt(for udid: String) -> Date? {
        let plist = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Developer/CoreSimulator/Devices")
            .appendingPathComponent(udid)
            .appendingPathComponent("device.plist")
        guard let data = try? Data(contentsOf: plist),
              let values = try? PropertyListSerialization.propertyList(from: data, format: nil)
                as? [String: Any] else { return nil }
        return values["lastUsedAt"] as? Date
    }

    static func parseDate(_ string: String?) -> Date? {
        guard let string else { return nil }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractional.date(from: string) ?? ISO8601DateFormatter().date(from: string)
    }
}
