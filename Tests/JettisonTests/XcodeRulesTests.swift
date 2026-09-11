import Testing
import Foundation
import JettisonTestSupport
@testable import Jettison

struct DeviceSupportRulesTests {
    let settings = Settings()

    @Test func keepsNewestPerHardwareModel() {
        let newest = Fixtures.deviceSupport(version: "18.7.8", build: "22H422", modifiedAt: daysAgo(200))
        let older = Fixtures.deviceSupport(version: "18.5", build: "22F76", modifiedAt: daysAgo(200))
        let items = DeviceSupportRules.classify([newest, older], settings: settings, now: testNow)
        #expect(items.count == 1)
        #expect(items[0].url == older.url)
        #expect(items[0].isAuto)
    }

    @Test func recentDebugSessionProtectsOlderVersion() {
        let newest = Fixtures.deviceSupport(version: "18.7.8", build: "22H422", modifiedAt: daysAgo(200))
        let activeOlder = Fixtures.deviceSupport(version: "18.5", build: "22F76", modifiedAt: daysAgo(5))
        let items = DeviceSupportRules.classify([newest, activeOlder], settings: settings, now: testNow)
        #expect(items.isEmpty)
    }

    @Test func recentSupersededBuildOfSameVersionIsCleaned() {
        let newest = Fixtures.deviceSupport(version: "27.0", build: "24A5430a", modifiedAt: daysAgo(2))
        let superseded = Fixtures.deviceSupport(version: "27.0", build: "24A5424a", modifiedAt: daysAgo(5))
        let items = DeviceSupportRules.classify([newest, superseded], settings: settings, now: testNow)
        #expect(items.count == 1)
        #expect(items[0].url == superseded.url)
        #expect(items[0].autoReason?.contains("superseded build for 27.0") == true)
    }

    @Test func differentHardwareIsIndependent() {
        let phone = Fixtures.deviceSupport(hardware: "iPhone13,3", modifiedAt: daysAgo(200))
        let pad = Fixtures.deviceSupport(hardware: "iPad13,1", modifiedAt: daysAgo(200))
        let items = DeviceSupportRules.classify([phone, pad], settings: settings, now: testNow)
        #expect(items.isEmpty)
    }
}

struct DerivedDataRulesTests {
    let settings = Settings()

    @Test func staleProjectFolderIsAutoCleaned() {
        let stale = Fixtures.derivedData(project: "AuctionShack", modifiedAt: daysAgo(45))
        let fresh = Fixtures.derivedData(project: "DevCenter", modifiedAt: daysAgo(3))
        let items = DerivedDataRules.classify([stale, fresh], settings: settings, now: testNow)
        #expect(items.count == 1)
        #expect(items[0].title == "AuctionShack")
    }

    @Test func duplicateHashFoldersKeepOnlyNewest() {
        let newer = Fixtures.derivedData(project: "Personily", folder: "Personily-aaaa",
                                         modifiedAt: daysAgo(1))
        let orphaned = Fixtures.derivedData(project: "Personily", folder: "Personily-bbbb",
                                            modifiedAt: daysAgo(10))
        let items = DerivedDataRules.classify([newer, orphaned], settings: settings, now: testNow)
        #expect(items.count == 1)
        #expect(items[0].url == orphaned.url)
        #expect(items[0].autoReason?.contains("duplicate") == true)
    }

    @Test func sharedCachesAreReviewLevers() {
        let cache = Fixtures.derivedData(project: nil, folder: "ModuleCache.noindex",
                                         sizeBytes: 9_900_000_000, modifiedAt: daysAgo(1))
        let items = DerivedDataRules.classify([cache], settings: settings, now: testNow)
        #expect(items.count == 1)
        #expect(!items[0].isAuto)
        #expect(items[0].chipKinds == [.buildCacheLever])
    }
}

struct ArchiveRulesTests {
    @Test func supersededBuildsAreFlaggedButNeverAuto() {
        let newer = Fixtures.archive(build: "871")
        let older = Fixtures.archive(build: "870")
        let items = ArchiveRules.classify([newer, older], settings: Settings(), now: testNow)
        #expect(items.count == 2)
        #expect(items.allSatisfy { !$0.isAuto })
        let flagged = items.filter { $0.chipKinds.contains(.supersededBuild) }
        #expect(flagged.count == 1)
        #expect(flagged[0].url == older.url)
    }
}
