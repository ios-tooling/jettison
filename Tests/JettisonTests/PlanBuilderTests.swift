import Testing
import Foundation
@testable import Jettison

struct PlanBuilderTests {
    private func item(_ method: DeletionMethod, bytes: Int64 = 100) -> Item {
        Item(id: Item.ID(rawValue: method.commandPreview), category: .janitor,
             title: "x", sizeBytes: bytes, tier: .auto(reason: "test"), method: method)
    }

    @Test func stepsArePhaseOrderedWithChasersAppended() {
        let plan = PlanBuilder.plan(for: [
            item(.remove(path: "/tmp/x")),
            item(.simctlRuntimeDelete(identifier: "r1")),
            item(.simctlDeviceDelete(udid: "d1")),
        ])
        #expect(plan.steps.map(\.phase) == plan.steps.map(\.phase).sorted())
        #expect(plan.steps.first?.method == .simctlDeviceDelete(udid: "d1"))
        #expect(plan.steps.contains { $0.method == .simctlDeleteUnavailable })
        #expect(plan.steps.contains {
            if case .dyldCacheSweep = $0.method { return true }
            return false
        })
        #expect(plan.steps.last?.method == .remove(path: "/tmp/x"))
    }

    @Test func noChasersWithoutRuntimeDeletions() {
        let plan = PlanBuilder.plan(for: [item(.remove(path: "/tmp/x")),
                                          item(.simctlDeviceDelete(udid: "d1"))])
        #expect(!plan.steps.contains { $0.method == .simctlDeleteUnavailable })
        #expect(plan.steps.count == 2)
    }

    @Test func chasersAreDeduplicatedAcrossRuntimes() {
        let plan = PlanBuilder.plan(for: [item(.simctlRuntimeDelete(identifier: "r1")),
                                          item(.simctlRuntimeDelete(identifier: "r2"))])
        #expect(plan.steps.filter { $0.method == .simctlDeleteUnavailable }.count == 1)
        #expect(plan.steps.count == 4)
        #expect(plan.estimatedBytes == 200)
    }
}
