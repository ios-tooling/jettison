import Testing
import Foundation
import JettisonTestSupport
@testable import Jettison

struct RuntimeRulesTests {
    let settings = Settings()

    @Test func newestPerPlatformIsCleanedWhenLongUnused() {
        let newest = Fixtures.runtime(identifier: "new", version: "18.4", lastUsedAt: daysAgo(400))
        let older = Fixtures.runtime(identifier: "old", version: "17.5", build: "21F79",
                                     lastUsedAt: daysAgo(400))
        let items = RuntimeRules.classify([newest, older], settings: settings, now: testNow)
        #expect(Set(items.map(\.id)) == Set([
            Item.ID(category: .simulatorRuntimes, key: "new"),
            Item.ID(category: .simulatorRuntimes, key: "old"),
        ]))
    }

    @Test func outdatedBuildIsAutoCleanedEvenIfRecentlyUsed() {
        let current = Fixtures.runtime(identifier: "b2", version: "26.0", build: "23A200",
                                       lastUsedAt: daysAgo(1))
        let outdated = Fixtures.runtime(identifier: "b1", version: "26.0", build: "23A100",
                                        lastUsedAt: daysAgo(1))
        let items = RuntimeRules.classify([current, outdated], settings: settings, now: testNow)
        #expect(items.count == 1)
        #expect(items[0].autoReason?.contains("superseded") == true)
        #expect(items[0].method == .simctlRuntimeDelete(identifier: "b1"))
    }

    @Test func neverUsedRuntimeRespectsDownloadGrace() {
        let newest = Fixtures.runtime(identifier: "guard", version: "26.1")
        let fresh = Fixtures.runtime(identifier: "fresh", version: "26.0", installedAt: daysAgo(10))
        let aged = Fixtures.runtime(identifier: "aged", version: "25.0", installedAt: daysAgo(45))
        let items = RuntimeRules.classify([newest, fresh, aged], settings: settings, now: testNow)
        #expect(items.map { $0.id } == [Item.ID(category: .simulatorRuntimes, key: "aged")])
        #expect(items[0].autoReason == "never used")
    }

    @Test func soleNeverUsedPlatformRuntimeIsCleanedAfterGrace() {
        let watchOS = Fixtures.runtime(identifier: "watch", platform: "watchOS", version: "11.5",
                                       installedAt: daysAgo(45))
        let items = RuntimeRules.classify([watchOS], settings: settings, now: testNow)
        #expect(items.map(\.id) == [Item.ID(category: .simulatorRuntimes, key: "watch")])
        #expect(items[0].autoReason == "never used")
    }

    @Test func unusedWindowSeparatesKeepFromClean() {
        let newest = Fixtures.runtime(identifier: "guard", version: "26.1")
        let stale = Fixtures.runtime(identifier: "stale", version: "26.0", lastUsedAt: daysAgo(200))
        let active = Fixtures.runtime(identifier: "active", version: "25.0", lastUsedAt: daysAgo(100))
        let items = RuntimeRules.classify([newest, stale, active], settings: settings, now: testNow)
        #expect(items.map { $0.id } == [Item.ID(category: .simulatorRuntimes, key: "stale")])
    }

    @Test func undeletableRuntimesAreNeverOffered() {
        let newest = Fixtures.runtime(identifier: "guard", version: "26.1")
        let pinned = Fixtures.runtime(identifier: "pinned", version: "25.0",
                                      lastUsedAt: daysAgo(400), deletable: false)
        let items = RuntimeRules.classify([newest, pinned], settings: settings, now: testNow)
        #expect(items.isEmpty)
    }
}
