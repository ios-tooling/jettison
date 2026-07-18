import Testing
import Foundation
import JettisonTestSupport
@testable import Jettison

struct SimulatorDeviceRulesTests {
    let settings = Settings()

    @Test func unavailableDeviceIsAutoCleaned() {
        let device = Fixtures.device(udid: "dead", isAvailable: false)
        let items = SimulatorDeviceRules.classify([device], settings: settings, now: testNow)
        #expect(items.count == 1)
        #expect(items[0].isAuto)
        #expect(items[0].method == .simctlDeviceDelete(udid: "dead"))
    }

    @Test func bigStaleDeviceGetsReviewedWithChips() {
        let device = Fixtures.device(sizeBytes: 3_000_000_000, lastBootedAt: daysAgo(120))
        let items = SimulatorDeviceRules.classify([device], settings: settings, now: testNow)
        #expect(items.count == 1)
        #expect(!items[0].isAuto)
        #expect(items[0].chipKinds.contains(.stale))
    }

    @Test func duplicatePairFlagsAllButMostRecentlyBooted() {
        let recent = Fixtures.device(udid: "a", lastBootedAt: daysAgo(10))
        let older = Fixtures.device(udid: "b", sizeBytes: 2_000_000_000, lastBootedAt: daysAgo(50))
        let items = SimulatorDeviceRules.classify([recent, older], settings: settings, now: testNow)
        let flagged = items.filter { $0.chipKinds.contains(.duplicateDevice) }
        #expect(flagged.count == 1)
        #expect(flagged[0].id == Item.ID(category: .simulatorDevices, key: "b"))
    }

    @Test func smallFreshUniqueDeviceIsNotSurfaced() {
        let device = Fixtures.device(sizeBytes: 20_000_000, lastBootedAt: daysAgo(2))
        let items = SimulatorDeviceRules.classify([device], settings: settings, now: testNow)
        #expect(items.isEmpty)
    }

    @Test func tinyNeverBootedDeviceIsNoise() {
        let device = Fixtures.device(sizeBytes: 20_000, lastBootedAt: nil)
        let items = SimulatorDeviceRules.classify([device], settings: settings, now: testNow)
        #expect(items.isEmpty)
    }
}

struct DownloadsRulesTests {
    let settings = Settings()

    @Test func sizeFloorFiltersSmallFiles() {
        let small = Fixtures.download(name: "note.pdf", sizeBytes: 50_000_000)
        let large = Fixtures.download(name: "Xcode.xip", sizeBytes: 3_000_000_000)
        let items = DownloadsRules.classify([small, large], settings: settings, now: testNow)
        #expect(items.count == 1)
        #expect(items[0].title == "Xcode.xip")
    }

    @Test func installerAndStaleChipsDecorate() {
        let installer = Fixtures.download(name: "app.dmg", sizeBytes: 400_000_000,
                                          installer: true, modifiedAt: daysAgo(60))
        let items = DownloadsRules.classify([installer], settings: settings, now: testNow)
        #expect(items[0].chipKinds.sorted { $0.rawValue < $1.rawValue } == [.installer, .stale])
        #expect(items[0].method == .trash(path: "/downloads/app.dmg"))
    }
}

struct JanitorRulesTests {
    let settings = Settings()

    @Test func smallLogIsLeftAlone() {
        let log = DiscoveredEntry(url: URL(fileURLWithPath: "/logs/CoreSimulator.log"),
                                  title: "CoreSimulator.log", sizeBytes: 500_000_000,
                                  facts: .logFile(heldOpen: true))
        #expect(JanitorRules.classify([log], settings: settings, now: testNow).isEmpty)
    }

    @Test func hugeHeldOpenLogIsTruncatedInPlace() {
        let log = DiscoveredEntry(url: URL(fileURLWithPath: "/logs/CoreSimulator.log"),
                                  title: "CoreSimulator.log", sizeBytes: 93_000_000_000,
                                  facts: .logFile(heldOpen: true))
        let items = JanitorRules.classify([log], settings: settings, now: testNow)
        #expect(items.count == 1)
        #expect(items[0].isAuto)
        #expect(items[0].method == .truncateInPlace(path: "/logs/CoreSimulator.log"))
    }

    @Test func cachesAutoAndLeversReview() {
        let cache = DiscoveredEntry(url: URL(fileURLWithPath: "/caches/com.apple.dt.Xcode"),
                                    title: "com.apple.dt.Xcode", sizeBytes: 19_000_000, facts: .cache)
        let lever = DiscoveredEntry(url: URL(fileURLWithPath: "/caches/org.swift.swiftpm"),
                                    title: "org.swift.swiftpm", sizeBytes: 5_500_000_000,
                                    facts: .file(kind: .buildCacheLever(name: "SwiftPM cache")))
        let items = JanitorRules.classify([cache, lever], settings: settings, now: testNow)
        #expect(items.count == 2)
        #expect(items.filter(\.isAuto).count == 1)
        #expect(items.first { !$0.isAuto }?.chipKinds == [.buildCacheLever])
    }
}
