import Testing
import Foundation
import JettisonTestSupport
@testable import Jettison

struct ProjectBuildRulesTests {
    let settings = Settings()

    @Test func staleIgnoredFolderIsAutoCleaned() {
        let stale = Fixtures.projectBuild(project: "Tools/App/Internal", modifiedAt: daysAgo(45))
        let fresh = Fixtures.projectBuild(project: "Tools/Other", modifiedAt: daysAgo(3))
        let items = ProjectBuildRules.classify([stale, fresh], settings: settings, now: testNow)
        #expect(items.count == 1)
        #expect(items[0].id == Item.ID(category: .derivedData, key: "/projects/Tools/App/Internal/.build"))
        #expect(items[0].title == "Tools/App/Internal")
        #expect(items[0].detail == ".build")
        #expect(items[0].lastUsedAt == daysAgo(45))
        #expect(items[0].autoReason == "untouched for 30+ days")
        #expect(items[0].method == .removeIfUntouched(path: "/projects/Tools/App/Internal/.build",
                                                      since: daysAgo(30)))
        #expect(items[0].method.commandPreview == "remove /projects/Tools/App/Internal/.build")
    }

    @Test func unconfirmedFolderIsReviewedNeverAuto() {
        let stale = Fixtures.projectBuild(git: .unconfirmed, modifiedAt: daysAgo(400))
        let fresh = Fixtures.projectBuild(project: "Fresh", git: .unconfirmed, modifiedAt: daysAgo(3))
        let items = ProjectBuildRules.classify([stale, fresh], settings: settings, now: testNow)
        #expect(items.count == 1)
        #expect(!items[0].isAuto)
        #expect(items[0].chipKinds == [.stale])
        #expect(items[0].method == .removeIfUntouched(path: "/projects/Tools/App/.build", since: daysAgo(30)))
    }

    @Test(arguments: [DiscoveredEntry.GitStanding.tracked, .insideIgnored])
    func foldersGitVouchesForAreNeverListed(git: DiscoveredEntry.GitStanding) {
        let folder = Fixtures.projectBuild(git: git, modifiedAt: daysAgo(400))
        #expect(ProjectBuildRules.classify([folder], settings: settings, now: testNow).isEmpty)
    }

    @Test func thresholdFollowsSettings() {
        var settings = Settings()
        settings.derivedDataStaleDays = 60
        let folder = Fixtures.projectBuild(modifiedAt: daysAgo(45))
        #expect(ProjectBuildRules.classify([folder], settings: settings, now: testNow).isEmpty)
    }

    @Test func projectFoldersStayOutOfTheDuplicateRule() {
        let xcode = Fixtures.derivedData(project: "App", folder: "App-aaaa", modifiedAt: daysAgo(5))
        let builds = [".build", "build", "DerivedData"].map {
            Fixtures.projectBuild(project: "App", folder: $0, modifiedAt: daysAgo(2))
        }
        let items = RuleEngine.items(for: .derivedData, entries: [xcode] + builds,
                                     settings: settings, now: testNow)
        #expect(items.isEmpty)
    }
}
