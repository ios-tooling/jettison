import Testing
import Foundation
@testable import Jettison

/// What git says about a folder, asked of real temporary repos.
struct ProjectBuildGitTests {
    private func standing(_ entries: [DiscoveredEntry]) -> [String: DiscoveredEntry.GitStanding] {
        Dictionary(uniqueKeysWithValues: entries.compactMap { entry in
            guard case .projectBuild(let git) = entry.facts else { return nil }
            return (entry.title, git)
        })
    }

    @Test func ignoredAtTheTopAndInASubfolder() async throws {
        let projects = try TemporaryProjects()
        try await projects.addRepo("App", ignoring: ".build\n")
        try projects.addBuild("App/.build", daysOld: 60)
        try projects.addBuild("App/Internal/.build", daysOld: 60)
        #expect(standing(try await projects.scan()) == ["App": .ignored, "App/Internal": .ignored])
    }

    @Test func trackedFilesWinOverIgnoreRules() async throws {
        let projects = try TemporaryProjects()
        try await projects.addRepo("App", ignoring: "build\n")
        try projects.addBuild("App/build", daysOld: 60)
        try await projects.git("App", "add", "-f", "build/objects/main.o")
        #expect(standing(try await projects.scan()) == ["App": .tracked])
    }

    @Test func trackedUnderAnotherCaseIsStillTracked() async throws {
        let projects = try TemporaryProjects()
        try await projects.addRepo("App", ignoring: "build\n")
        try projects.addBuild("App/Build", daysOld: 60)
        try await projects.git("App", "add", "-f", "Build/objects/main.o")
        try FileManager.default.moveItem(at: projects.url("App/Build"), to: projects.url("App/build"))
        #expect(standing(try await projects.scan()) == ["App": .tracked])
    }

    @Test func folderInsideSomethingIgnored() async throws {
        let projects = try TemporaryProjects()
        try await projects.addRepo("Site", ignoring: ".venv\nbuild\n")
        try projects.addBuild("Site/.venv/lib/operations/build", daysOld: 60)
        #expect(standing(try await projects.scan()) == ["Site/.venv/lib/operations": .insideIgnored])
    }

    @Test func notIgnoredOrNotInARepo() async throws {
        let projects = try TemporaryProjects()
        try await projects.addRepo("App")
        try projects.addBuild("App/build", daysOld: 60)
        try projects.addBuild("Loose/build", daysOld: 60)
        #expect(standing(try await projects.scan()) == ["App": .unconfirmed, "Loose": .unconfirmed])
    }

    @Test func brokenRepoIsUnconfirmed() async throws {
        let projects = try TemporaryProjects()
        try await projects.addRepo("App", ignoring: "build\n")
        try projects.addBuild("App/build", daysOld: 60)
        try Data("garbage".utf8).write(to: projects.url("App/.git/index"))
        #expect(standing(try await projects.scan()) == ["App": .unconfirmed])
    }

    @Test func ignoredCloneCalledBuildIsUnconfirmed() async throws {
        let projects = try TemporaryProjects()
        try await projects.addRepo("App", ignoring: "build\n")
        try projects.addBuild("App/build", daysOld: 60)
        try Data("gitdir: elsewhere".utf8).write(to: projects.url("App/build/.git"))
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -60 * 86_400)],
                                              ofItemAtPath: projects.url("App/build/.git").path)
        #expect(standing(try await projects.scan()) == ["App": .unconfirmed])
    }
}
