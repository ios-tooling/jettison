import Foundation

/// Executes one plan step, returning the bytes actually freed. The real
/// executor routes through owning tools; tests record and pretend.
public protocol DeletionExecuting: Sendable {
    func execute(_ step: CleanPlan.Step, dryRun: Bool) async throws -> Int64
}
