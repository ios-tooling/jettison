import Foundation

/// Ordering helpers for OS version strings ("18.4.1") and Apple build strings
/// ("22E238"): numeric-aware so "18.4" > "17.5" and "22E238" > "21F79".
enum VersionOrdering {
    static func compareVersions(_ lhs: String, _ rhs: String) -> ComparisonResult {
        let left = lhs.split(separator: ".").map { Int($0) ?? 0 }
        let right = rhs.split(separator: ".").map { Int($0) ?? 0 }
        for index in 0..<max(left.count, right.count) {
            let a = index < left.count ? left[index] : 0
            let b = index < right.count ? right[index] : 0
            if a != b { return a < b ? .orderedAscending : .orderedDescending }
        }
        return .orderedSame
    }

    static func compareBuilds(_ lhs: String, _ rhs: String) -> ComparisonResult {
        lhs.compare(rhs, options: .numeric)
    }

    /// Compares (version, build) pairs; version wins, build breaks ties.
    static func compare(version lv: String, build lb: String,
                        against rv: String, build rb: String) -> ComparisonResult {
        let versions = compareVersions(lv, rv)
        return versions == .orderedSame ? compareBuilds(lb, rb) : versions
    }
}

extension Date {
    func isOlder(thanDays days: Int, now: Date) -> Bool {
        now.timeIntervalSince(self) > TimeInterval(days) * 86_400
    }
}
