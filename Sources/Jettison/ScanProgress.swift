import Foundation

public struct ScanProgress: Equatable, Sendable {
    public var completedCategories = 0
    public var totalCategories = 0
    public var currentCategory: CleanupCategory?
    public var detail: String?

    public init() {}

    public var fractionCompleted: Double {
        guard totalCategories > 0 else { return 0 }
        return Double(completedCategories) / Double(totalCategories)
    }
}
