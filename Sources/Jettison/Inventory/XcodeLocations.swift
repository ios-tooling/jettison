import Foundation

/// Every path Jettison reads, in one place.
struct XcodeLocations: Sendable {
    var home = FileManager.default.homeDirectoryForCurrentUser

    var library: URL { home.appendingPathComponent("Library") }
    var xcode: URL { library.appendingPathComponent("Developer/Xcode") }

    var derivedData: URL { xcode.appendingPathComponent("DerivedData") }
    var archives: URL { xcode.appendingPathComponent("Archives") }
    var products: URL { xcode.appendingPathComponent("Products") }
    var documentationCache: URL { xcode.appendingPathComponent("DocumentationCache") }
    var userData: URL { xcode.appendingPathComponent("UserData") }
    var previews: URL { userData.appendingPathComponent("Previews") }

    var deviceSupportRoots: [(platform: String, url: URL)] {
        ["iOS", "watchOS", "macOS", "tvOS", "visionOS"].map {
            ($0, xcode.appendingPathComponent("\($0) DeviceSupport"))
        }
    }

    var xcpgDevices: URL { library.appendingPathComponent("Developer/XCPGDevices") }
    var userCoreSimulatorCaches: URL { library.appendingPathComponent("Developer/CoreSimulator/Caches") }
    var coreSimulatorLogs: URL { library.appendingPathComponent("Logs/CoreSimulator") }
    var coreSimulatorLog: URL { coreSimulatorLogs.appendingPathComponent("CoreSimulator.log") }

    var caches: URL { library.appendingPathComponent("Caches") }
    var swiftPMCache: URL { caches.appendingPathComponent("org.swift.swiftpm") }
    var downloads: URL { home.appendingPathComponent("Downloads") }

    var userToolchains: URL { library.appendingPathComponent("Developer/Toolchains") }
    static let systemToolchains = URL(fileURLWithPath: "/Library/Developer/Toolchains")
    static let systemDyldCacheRoot = URL(fileURLWithPath: "/Library/Developer/CoreSimulator/Caches/dyld")

    var namedDevCaches: [(name: String, url: URL)] {
        [("Homebrew", caches.appendingPathComponent("Homebrew")),
         ("CocoaPods", caches.appendingPathComponent("CocoaPods")),
         ("npm", home.appendingPathComponent(".npm")),
         ("gradle", home.appendingPathComponent(".gradle"))]
    }

    /// Directories in ~/Library/Caches another category already owns.
    func isOwnedCachesEntry(_ url: URL) -> Bool {
        let name = url.lastPathComponent
        return name.hasPrefix("com.apple.dt.") || name == "org.swift.swiftpm"
            || name == "Homebrew" || name == "CocoaPods"
    }
}
