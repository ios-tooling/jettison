import Testing
import Foundation
import JettisonTestSupport
@testable import Jettison

/// The age check that runs again as a build folder is deleted, on the real disk.
struct ProjectBuildDeletionTests {
    private func removal(of folder: URL) -> CleanPlan.Step {
        let cutoff = Date(timeIntervalSinceNow: -30 * 86_400)
        return CleanPlan.Step(id: 0, phase: .fileOperations,
                              method: .removeIfUntouched(path: folder.path, since: cutoff),
                              itemIDs: [], estimatedBytes: 500)
    }

    @Test func staleFolderIsRemovedAndItsMeasurementDropped() async throws {
        let projects = try TemporaryProjects()
        try projects.addBuild("App/.build", daysOld: 60)
        let folder = try #require(try await projects.scan().first?.url)
        #expect(await FileSystemProbe.cache.tree(for: folder.path) != nil)

        #expect(try await SystemExecutor().execute(removal(of: folder), dryRun: true) == 500)
        #expect(FileManager.default.fileExists(atPath: folder.path))

        #expect(try await SystemExecutor().execute(removal(of: folder), dryRun: false) == 500)
        #expect(!FileManager.default.fileExists(atPath: folder.path))
        #expect(await FileSystemProbe.cache.tree(for: folder.path) == nil)

        try projects.addBuild("App/.build", daysOld: 0)
        #expect(try await projects.scan().isEmpty)
    }

    @Test func folderRebuiltSinceTheScanIsKept() async throws {
        let projects = try TemporaryProjects()
        try projects.addBuild("App/.build", daysOld: 60)
        let folder = try #require(try await projects.scan().first?.url)
        try projects.addBuild("App/.build", daysOld: 0, folderDaysOld: 60)
        #expect(await FileSystemProbe.cache.tree(for: folder.path) != nil)

        await #expect(throws: SystemExecutor.ExecutionError.self) {
            try await SystemExecutor().execute(removal(of: folder), dryRun: false)
        }
        #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent("objects/main.o").path))
    }

    @Test @MainActor func cleanReportsTheRebuiltFolderAndRemovesTheRest() async throws {
        let projects = try TemporaryProjects()
        try projects.addBuild("Rebuilt/.build", daysOld: 60)
        try projects.addBuild("Dormant/.build", daysOld: 60)
        let inventory = FakeInventorySource(entries: [.derivedData: try await projects.scan()])
        let jettison = Jettison(inventory: inventory, executor: SystemExecutor())
        await jettison.scan([.derivedData])
        jettison.approveAll(in: .derivedData)
        try projects.addBuild("Rebuilt/.build", daysOld: 0)

        let report = try #require(await jettison.clean())
        #expect(report.failures.map(\.message) == ["Changed since the scan, so it wasn't removed"])
        #expect(report.cleanedItemIDs.count == 1)
        #expect(jettison[.derivedData].items.map(\.title) == ["Rebuilt"])
        #expect(FileManager.default.fileExists(atPath: projects.url("Rebuilt/.build").path))
        #expect(!FileManager.default.fileExists(atPath: projects.url("Dormant/.build").path))
    }
}
