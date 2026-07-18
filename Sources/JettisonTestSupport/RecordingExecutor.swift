import Foundation
import Jettison

/// Records every step instead of deleting anything; can be told to fail
/// specific methods so failure paths are testable.
public actor RecordingExecutor: DeletionExecuting {
    public struct PlannedFailure: Error, LocalizedError {
        public let method: DeletionMethod
        public var errorDescription: String? { "Planned failure: \(method.commandPreview)" }
    }

    public private(set) var executedSteps: [CleanPlan.Step] = []
    public private(set) var dryRunSteps: [CleanPlan.Step] = []
    private let failingMethods: Set<DeletionMethod>

    public init(failingMethods: Set<DeletionMethod> = []) {
        self.failingMethods = failingMethods
    }

    public func execute(_ step: CleanPlan.Step, dryRun: Bool) async throws -> Int64 {
        if failingMethods.contains(step.method) { throw PlannedFailure(method: step.method) }
        if dryRun {
            dryRunSteps.append(step)
        } else {
            executedSteps.append(step)
        }
        return step.estimatedBytes
    }
}
