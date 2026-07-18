import Foundation

/// Every window and threshold Jettison uses, with its default. Persistence and
/// sync are the host's job; the framework only reads the values it's given.
public struct Settings: Codable, Sendable, Equatable {
    // Simulator runtime images
    public var runtimeUnusedDays = 180
    public var runtimeNeverUsedGraceDays = 30

    // DeviceSupport
    public var deviceSupportRecentDays = 30

    // DerivedData
    public var derivedDataStaleDays = 30

    // Simulator devices (review list)
    public var deviceReviewMinimumBytes: Int64 = 1_073_741_824
    public var deviceStaleDays = 90

    // Downloads (review list)
    public var downloadsMinimumBytes: Int64 = 100_000_000
    public var downloadsStaleDays = 30

    // Generic large-data scanner (review list)
    public var largeDataMinimumBytes: Int64 = 500_000_000

    // CoreSimulator.log truncation
    public var logTruncationMinimumBytes: Int64 = 1_073_741_824

    // Nudge
    public var nudgeIntervalHours = 6
    public var nudgeThresholdBytes: Int64 = 25_000_000_000

    public var enabledCategories = Set(CleanupCategory.allCases)

    public init() {}
}
