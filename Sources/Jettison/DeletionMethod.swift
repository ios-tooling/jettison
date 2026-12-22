import Foundation

/// How an item will be removed. Deletion always routes through the owning tool
/// when one exists; raw removal is the last resort.
public enum DeletionMethod: Hashable, Sendable, Codable {
    case simctlDeviceDelete(udid: String)
    case simctlRuntimeDelete(identifier: String)
    case simctlDeleteUnavailable
    case dyldCacheSweep(path: String)
    case truncateInPlace(path: String)
    case trash(path: String)
    case remove(path: String)
    /// Removes a folder only if nothing inside it is newer than `since` at the
    /// moment of deletion; the scan that offered it may be hours old.
    case removeIfUntouched(path: String, since: Date)

    public var commandPreview: String {
        switch self {
        case .simctlDeviceDelete(let udid): "xcrun simctl delete \(udid)"
        case .simctlRuntimeDelete(let identifier): "xcrun simctl runtime delete \(identifier)"
        case .simctlDeleteUnavailable: "xcrun simctl delete unavailable"
        case .dyldCacheSweep(let path): "remove orphaned dyld cache \(path)"
        case .truncateInPlace(let path): "truncate \(path)"
        case .trash(let path): "move to Trash: \(path)"
        case .remove(let path), .removeIfUntouched(let path, _): "remove \(path)"
        }
    }

    var phase: CleanPlan.Phase {
        switch self {
        case .simctlDeviceDelete: .simulatorDevices
        case .simctlRuntimeDelete: .simulatorRuntimes
        case .simctlDeleteUnavailable: .unavailableSweep
        case .dyldCacheSweep: .dyldSweep
        case .truncateInPlace, .trash, .remove, .removeIfUntouched: .fileOperations
        }
    }
}
