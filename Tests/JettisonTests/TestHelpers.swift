import Foundation
@testable import Jettison

let testNow = Date(timeIntervalSince1970: 1_800_000_000)

func daysAgo(_ days: Int) -> Date {
    testNow.addingTimeInterval(-Double(days) * 86_400)
}

extension Item {
    var autoReason: String? {
        if case .auto(let reason) = tier { return reason }
        return nil
    }

    var chipKinds: [SuggestionChip.Kind] { chips.map(\.kind) }
}
