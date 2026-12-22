import Testing
import Foundation
@testable import Jettison

/// Finding and dating build folders on the real disk.
struct ProjectBuildInventoryTests {
    @Test func findsAllThreeNamesIncludingHiddenPaths() async throws {
        let projects = try TemporaryProjects()
        try projects.addBuild("App/build", daysOld: 60)
        try projects.addBuild("App/DerivedData", daysOld: 60)
        try projects.addBuild("App/.claude/worktrees/fix/.build", daysOld: 60)
        try projects.addBuild("App/builds", daysOld: 60)
        let found = Set(try await projects.scan().map { "\($0.title)|\($0.url?.lastPathComponent ?? "")" })
        #expect(found == ["App|build", "App|DerivedData", "App/.claude/worktrees/fix|.build"])
    }

    @Test func skipsMatchesNestedInPlacesItShouldNotEnter() async throws {
        let projects = try TemporaryProjects()
        for path in ["App/.build", "App/.build/checkouts/Lib/build", "App/node_modules/lib/build",
                     "App/.git/build", "App/Tool.app/Contents/build"] {
            try projects.addBuild(path, daysOld: 60)
        }
        // Adding the nested checkout touched its parents; put their age back.
        for path in ["App/.build", "App/.build/checkouts", "App/.build/checkouts/Lib"] {
            try projects.age(projects.url(path), days: 60)
        }
        try projects.addBuild("Elsewhere/output", daysOld: 60)
        try FileManager.default.createSymbolicLink(at: projects.url("App/build"),
                                                   withDestinationURL: projects.url("Elsewhere/output"))
        #expect(try await projects.scan().map(\.url?.path) == [projects.url("App/.build").path])
    }

    @Test func ageComesFromTheContentsNotTheFolder() async throws {
        let projects = try TemporaryProjects()
        try projects.addBuild("Active/.build", daysOld: 2, folderDaysOld: 60)
        try projects.addBuild("Dormant/.build", daysOld: 45, folderDaysOld: 1)
        let entries = try await projects.scan()
        #expect(entries.map(\.title) == ["Dormant"])
        let newest = try #require(entries.first?.modifiedAt)
        #expect(abs(newest.timeIntervalSinceNow + 45 * 86_400) < 60)
        #expect(entries.first.map { $0.sizeBytes >= 10_000 } == true)
    }

    @Test func rootsAreAskedEveryScanAndOverlapsListOnce() async throws {
        let projects = try TemporaryProjects()
        try projects.addBuild("App/.build", daysOld: 60)
        let roots = Roots()
        let inventory = DiskInventory(projectRoots: { await roots.urls })
        #expect(try await inventory.projectBuildEntries(settings: Settings(), progress: { _ in }).isEmpty)
        await roots.set([projects.root, projects.url("App")])
        #expect(try await inventory.projectBuildEntries(settings: Settings(), progress: { _ in }).count == 1)
    }

    @Test func cancelledScanThrows() async throws {
        let projects = try TemporaryProjects()
        try projects.addBuild("App/.build", daysOld: 60)
        let scan = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await projects.scan()
        }
        await #expect(throws: CancellationError.self) { try await scan.value }
    }

    private actor Roots {
        var urls: [URL] = []
        func set(_ urls: [URL]) { self.urls = urls }
    }
}
