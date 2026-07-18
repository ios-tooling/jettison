import Foundation

/// The ordered set of deletion steps `clean()` will execute — also the
/// confirmation-sheet model. Chasers appear as ordinary steps.
public struct CleanPlan: Sendable, Equatable {
    /// Execution order. Devices go before runtimes so runtime deletion never
    /// strands device data; sweeps chase both.
    public enum Phase: Int, Comparable, Sendable, Codable, CaseIterable {
        case simulatorDevices
        case simulatorRuntimes
        case unavailableSweep
        case dyldSweep
        case fileOperations

        public static func < (lhs: Phase, rhs: Phase) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    public struct Step: Identifiable, Hashable, Sendable {
        public let id: Int
        public let phase: Phase
        public let method: DeletionMethod
        public let itemIDs: [Item.ID]
        public let estimatedBytes: Int64

        public var commandPreview: String { method.commandPreview }
    }

    public let steps: [Step]

    public init(steps: [Step]) { self.steps = steps }

    public var estimatedBytes: Int64 { steps.reduce(0) { $0 + $1.estimatedBytes } }
    public var isEmpty: Bool { steps.isEmpty }
}
