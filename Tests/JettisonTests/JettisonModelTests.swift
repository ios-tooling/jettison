import Testing
import Foundation
import JettisonTestSupport
@testable import Jettison

@MainActor
struct JettisonModelTests {
    private func makeModel(executor: RecordingExecutor = RecordingExecutor()) -> Jettison {
        var settings = Settings()
        settings.enabledCategories = [.derivedData, .downloads]
        let inventory = FakeInventorySource(entries: [
            .derivedData: [Fixtures.derivedData(project: "App", folder: "App-aaaa",
                                                sizeBytes: 1_000, modifiedAt: daysAgo(60))],
            .downloads: [Fixtures.download(name: "big.dmg", sizeBytes: 200_000_000, installer: true)],
        ])
        return Jettison(settings: settings, inventory: inventory,
                        executor: executor, now: { testNow })
    }

    @Test func scanPopulatesCategoriesAndReclaimable() async {
        let jettison = makeModel()
        await jettison.scan()
        #expect(jettison.phase == .ready)
        #expect(jettison[.derivedData].autoItems.count == 1)
        #expect(jettison[.downloads].reviewItems.count == 1)
        #expect(jettison.reclaimableBytes == 1_000)

        jettison.approve(jettison[.downloads].reviewItems[0].id)
        #expect(jettison.reclaimableBytes == 200_001_000)
        jettison.revoke(jettison[.downloads].reviewItems[0].id)
        #expect(jettison.reclaimableBytes == 1_000)
    }

    @Test func excludedItemsAreNeverSelectedOrCounted() async {
        let executor = RecordingExecutor()
        let jettison = makeModel(executor: executor)
        await jettison.scan()
        let autoItem = jettison[.derivedData].autoItems[0]

        // Excluding an auto item removes it from the estimate and the plan —
        // exclusion is the host's "leave this alone" override, so it must
        // outrank the auto tier.
        jettison.exclude(autoItem.id)
        #expect(jettison.reclaimableBytes == 0)
        #expect(jettison.plan().isEmpty)

        // An approved review item that is also excluded stays unselected.
        let reviewItem = jettison[.downloads].reviewItems[0]
        jettison.approve(reviewItem.id)
        jettison.exclude(reviewItem.id)
        #expect(jettison.reclaimableBytes == 0)

        jettison.include(autoItem.id)
        jettison.include(reviewItem.id)
        #expect(jettison.reclaimableBytes == 200_001_000)
    }

    @Test func cleanSkipsExcludedItemsAndLeavesThemListed() async {
        let executor = RecordingExecutor()
        let jettison = makeModel(executor: executor)
        await jettison.scan()
        let autoItem = jettison[.derivedData].autoItems[0]
        jettison.approveAll(in: .downloads)
        jettison.exclude(autoItem.id)

        let report = await jettison.clean()

        #expect(report?.freedBytes == 200_000_000)
        #expect(jettison[.derivedData].items.count == 1)
        #expect(jettison[.downloads].items.isEmpty)
        // The exclusion survives the clean so a later rescan of the same item
        // stays unchecked.
        #expect(jettison.excluded.contains(autoItem.id))
    }

    @Test func cleanExecutesPlanRemovesItemsAndRecordsHistory() async throws {
        let executor = RecordingExecutor()
        let jettison = makeModel(executor: executor)
        let historyDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("jettison-tests-\(UUID().uuidString)")
        jettison.historyDirectory = historyDir
        defer { try? FileManager.default.removeItem(at: historyDir) }

        await jettison.scan()
        jettison.approveAll(in: .downloads)
        let report = await jettison.clean()

        #expect(report?.freedBytes == 200_001_000)
        #expect(report?.failures.isEmpty == true)
        #expect(jettison[.derivedData].items.isEmpty)
        #expect(jettison[.downloads].items.isEmpty)
        #expect(jettison.reclaimableBytes == 0)
        #expect(jettison.history.count == 1)
        #expect(jettison.lifetimeFreedBytes == 200_001_000)

        let executed = await executor.executedSteps
        #expect(executed.count == 2)
        let files = try FileManager.default.contentsOfDirectory(atPath: historyDir.path)
        #expect(files.filter { $0.hasSuffix(".json") }.count == 1)
    }

    @Test func failuresAreDataAndItemsSurvive() async {
        let failing: DeletionMethod = .remove(path: "/derived/App-aaaa")
        let executor = RecordingExecutor(failingMethods: [failing])
        let jettison = makeModel(executor: executor)

        await jettison.scan()
        let report = await jettison.clean()

        #expect(report?.failures.count == 1)
        #expect(report?.freedBytes == 0)
        #expect(jettison[.derivedData].items.count == 1)
        #expect(jettison.phase == .ready)
    }

    @Test func approvalsPruneToSurvivingItemsAfterRescan() async {
        let jettison = makeModel()
        await jettison.scan()
        jettison.approved.insert(Item.ID(rawValue: "downloads:/gone/away"))
        await jettison.scan()
        #expect(!jettison.approved.contains(Item.ID(rawValue: "downloads:/gone/away")))
    }
}
